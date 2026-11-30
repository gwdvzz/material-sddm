#!/usr/bin/env python3
"""Tests for sync/sddm-pixel-bubble-sync against SYNTHETIC fixture home directories.

These check the parsing and publishing logic. They do not (and cannot) check that
the formats match your real configuration files; run the helper with --dry-run on
your machine for that.

    python3 tests/test_sync.py
"""

import importlib.machinery
import importlib.util
import io
import json
import os
import stat
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
loader = importlib.machinery.SourceFileLoader("sync", str(ROOT / "sync" / "sddm-pixel-bubble-sync"))
spec = importlib.util.spec_from_loader("sync", loader)
sync = importlib.util.module_from_spec(spec)
loader.exec_module(sync)

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
JPG = b"\xff\xd8\xff\xe0" + b"\x00" * 64

FLAT = {"primary": "#d0bcff", "on_primary": "#381e72", "surface": "#141218", "on_surface": "#e6e0e9",
        "surface_container": "#211f26", "tertiary": "#efb8c8", "scrim": "#000000"}


class Fixture:
    def __init__(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.home = Path(self.tmp.name) / "home"
        self.state = Path(self.tmp.name) / "state"
        self.home.mkdir()
        self.cfg = self.home / ".config"
        self.cfg.mkdir()

    def write(self, rel, content, binary=False):
        p = self.home / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        if binary:
            p.write_bytes(content)
        else:
            p.write_text(content)
        return p

    def run(self, *extra):
        out, err = io.StringIO(), io.StringIO()
        with redirect_stdout(out), redirect_stderr(err):
            code = sync.main(["--home", str(self.home), "--state-dir", str(self.state), *extra])
        return code, out.getvalue(), err.getvalue()

    def conf(self):
        return (self.state / "theme.conf.user").read_text()

    def cleanup(self):
        self.tmp.cleanup()


class PaletteTests(unittest.TestCase):
    def test_flat_end4_colors_json(self):
        c, mode, alt = sync.extract_palette(FLAT, "auto")
        self.assertEqual(c["primary"], "d0bcff")
        self.assertEqual(mode, "dark")

    def test_light_detected_from_surface(self):
        flat = dict(FLAT, surface="#fef7ff", on_surface="#1d1b20")
        self.assertEqual(sync.extract_palette(flat, "auto")[1], "light")

    def test_caelestia_scheme_camel_case_no_hash(self):
        obj = {"name": "dynamic", "mode": "light",
               "colours": {"primary": "6750a4", "onPrimary": "ffffff", "surface": "fef7ff", "onSurface": "1d1b20",
                           "surfaceContainerHigh": "ece6f0"}}
        c, mode, alt = sync.extract_palette(obj, "auto")
        self.assertEqual(mode, "light")
        self.assertEqual(c["on_primary"], "ffffff")
        self.assertEqual(c["surface_container_high"], "ece6f0")

    def test_matugen_v2_dark_light_tables(self):
        obj = {"is_dark_mode": True, "colors": {
            "dark": {"primary": "#aaaaaa", "on_primary": "#111111", "surface": "#101010", "on_surface": "#eeeeee"},
            "light": {"primary": "#555555", "on_primary": "#ffffff", "surface": "#fafafa", "on_surface": "#111111"}}}
        self.assertEqual(sync.extract_palette(obj, "auto")[1], "dark")
        c, mode, alt = sync.extract_palette(obj, "light")
        self.assertEqual((mode, c["primary"]), ("light", "555555"))

    def test_matugen_v3_per_role_values(self):
        obj = {"colors": {r: {"dark": "#1%s1%s1%s" % (i, i, i), "light": "#e%s" % (str(i) * 5)}
                          for i, r in enumerate(["primary", "on_primary", "surface", "on_surface"])}}
        c, mode, alt = sync.extract_palette(obj, "dark")
        self.assertEqual(mode, "dark")
        self.assertEqual(len(c), 4)

    def test_missing_required_roles_rejected(self):
        self.assertIsNone(sync.extract_palette({"primary": "#ffffff"}, "auto"))

    def test_hex_normalisation(self):
        self.assertEqual(sync.norm_hex("#ABC"), "aabbcc")
        self.assertEqual(sync.norm_hex("#11223344"), "112233")
        self.assertIsNone(sync.norm_hex("blue"))
        self.assertIsNone(sync.norm_hex(12))


class DetectionTests(unittest.TestCase):
    def setUp(self):
        self.f = Fixture()

    def tearDown(self):
        self.f.cleanup()

    def wp(self, name, data=PNG):
        return self.f.write("Pictures/" + name, data, binary=True)

    def test_quickshell_wallpaper_for_hyprland_and_explicit_one_for_niri(self):
        shared = self.wp("shell.png")
        niri_img = self.wp("niri.jpg", JPG)
        self.f.write(".local/state/quickshell/user/generated/colors.json", json.dumps(FLAT))
        self.f.write(".config/illogical-impulse/config.json", json.dumps({"background": {"wallpaperPath": str(shared)}}))
        self.f.write(".config/hypr/hyprland/execs.conf", "$qsConfig = ii\nexec-once = qs -c $qsConfig &\n")
        self.f.write(".config/niri/config.kdl", 'spawn-at-startup "swaybg" "-i" "%s" "-m" "fill"\n' % niri_img)
        # Niri runs swaybg while Hyprland runs the shell: say so for Niri
        self.f.write(".config/sddm-pixel-bubble/sync.conf", "wallpaper_niri = %s\n" % niri_img)
        code, out, err = self.f.run()
        self.assertEqual(code, 0, err)
        conf = self.f.conf()
        self.assertIn("wallpaper_keys=niri hyprland", conf)
        self.assertIn("wallpaper_niri=%s/wallpapers/niri.jpg" % self.f.state, conf)
        self.assertIn("wallpaper_hyprland=%s/wallpapers/hyprland.png" % self.f.state, conf)
        self.assertIn("Quickshell", out)
        self.assertTrue((self.f.state / "wallpapers/niri.jpg").is_file())

    def test_quickshell_beats_stale_hyprpaper_but_never_switch_restores_tools(self):
        shared = self.wp("shell.png")
        old = self.wp("old.png")
        self.f.write(".config/illogical-impulse/config.json", json.dumps({"background": {"wallpaperPath": str(shared)}}))
        self.f.write(".config/hypr/hyprpaper.conf", "wallpaper = ,%s\n" % old)
        self.assertEqual(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {}).path, shared)
        self.assertEqual(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {"shared_fallback": "never"}).path, old)

    def test_hyprpaper_legacy_and_block_syntax(self):
        img = self.wp("a.png")
        self.f.write(".config/hypr/hyprpaper.conf", "preload = %s\nwallpaper = DP-1,cover:%s\n" % (img, img))
        self.assertEqual(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {}).path, img)
        self.f.write(".config/hypr/hyprpaper.conf", "wallpaper {\n    monitor =\n    path = %s\n    fit_mode = cover\n}\n" % img)
        self.assertEqual(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {}).path, img)

    def test_niri_spawn_sh_and_swww_with_option_values(self):
        img = self.wp("b.jpg", JPG)
        self.f.write(".config/niri/config.kdl",
                     '// spawn-at-startup "swaybg" "-i" "/nope.png"\nspawn-sh-at-startup "swaybg -i %s -m fill"\n' % img)
        self.assertEqual(sync.find_wallpaper("niri", self.f.home, self.f.cfg, {}).path, img)
        self.f.write(".config/niri/config.kdl", 'spawn-at-startup "swww" "img" "-t" "grow" "%s"\n' % img)
        self.assertEqual(sync.find_wallpaper("niri", self.f.home, self.f.cfg, {}).path, img)

    def test_hyprland_exec_once_swaybg_with_variable_and_tilde(self):
        self.f.write("Pictures/c.png", PNG, binary=True)
        self.f.write(".config/hypr/hyprland.conf", "$wall = ~/Pictures/c.png\nexec-once = swaybg -i $wall -m fill\n")
        res = sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {})
        self.assertTrue(res.ok, res.reason)
        self.assertEqual(res.path, self.f.home / "Pictures/c.png")

    def test_script_wallpaper_falls_back_to_quickshell_state(self):
        shared = self.wp("shell.png")
        self.f.write(".config/illogical-impulse/config.json", json.dumps({"background": {"wallpaperPath": str(shared)}}))
        self.f.write(".config/hypr/hyprland.conf", "exec-once = ~/.config/hypr/scripts/wallpaper.sh\n")
        res = sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {})
        self.assertTrue(res.ok, res.reason)
        self.assertEqual(res.path, shared)
        self.assertIn("Quickshell", res.how)

    def test_unresolvable_script_without_quickshell_is_reported_not_guessed(self):
        self.f.write(".config/hypr/hyprland.conf", "exec-once = ~/.config/hypr/scripts/wallpaper.sh\n")
        res = sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {})
        self.assertFalse(res.ok)
        self.assertIn("wallpaper.sh", res.reason)
        self.assertIn("sync.conf", res.reason)
        self.assertIn("Quickshell", res.reason)
        self.assertFalse(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {"shared_fallback": "never"}).ok)

    def test_quickshell_scan_finds_plain_quickshell_state(self):
        img = self.wp("plain.jpg", JPG)
        # a custom shell: any JSON key that mentions "wallpaper" counts, nested or not
        self.f.write(".config/quickshell/mine/state.json", json.dumps({"ui": {"theme": "x"}, "desktop": {"wallpaper": {"file": str(img)}}}))
        res = sync.find_wallpaper("niri", self.f.home, self.f.cfg, {})
        self.assertTrue(res.ok, res.reason)
        self.assertEqual(res.path, img)
        # a path.txt under a wallpaper folder works too, and the most recently changed source wins
        newer = self.wp("newer.png")
        self.f.write(".local/state/quickshell/user/generated/wallpaper/path.txt", str(newer) + "\n")
        path_txt = self.f.home / ".local/state/quickshell/user/generated/wallpaper/path.txt"
        state_json = self.f.home / ".config/quickshell/mine/state.json"
        os.utime(state_json, (1_700_000_000, 1_700_000_000))
        os.utime(path_txt, (1_700_000_100, 1_700_000_100))
        self.assertEqual(sync.scan_quickshell(self.f.home, self.f.cfg)[0][0], str(newer))  # newer path file beats an older JSON
        os.utime(path_txt, (1_700_000_000, 1_700_000_000))
        os.utime(state_json, (1_700_000_100, 1_700_000_100))
        self.assertEqual(sync.scan_quickshell(self.f.home, self.f.cfg)[0][0], str(img))    # and the other way round
        self.f.write(".config/quickshell/mine/state.json", json.dumps({"ui": {}}))
        self.assertEqual(sync.find_wallpaper("niri", self.f.home, self.f.cfg, {}).path, newer)

    def test_missing_niri_config_is_reported(self):
        res = sync.find_wallpaper("niri", self.f.home, self.f.cfg, {})
        self.assertFalse(res.ok)
        self.assertIn("not found", res.reason)

    def test_video_directory_missing_and_fake_image_are_rejected(self):
        self.f.write("Pictures/v.mp4", b"x" * 10, binary=True)
        self.f.write("Pictures/fake.png", b"not an image at all", binary=True)
        (self.f.home / "Pictures/dir").mkdir()
        for name, needle in (("v.mp4", "video"), ("fake.png", "not a PNG"), ("dir", "directory"), ("nope.png", "does not exist")):
            p, ext, why = sync.check_image(str(self.f.home / "Pictures" / name), self.f.home)
            self.assertIsNone(p)
            self.assertIn(needle, why)

    def test_file_url_gif_and_live_query(self):
        img = self.wp("url.png")
        # shells that store the wallpaper as a file:// URL (with escapes)
        self.f.write("Pictures/with space.png", PNG, binary=True)
        p, ext, why = sync.check_image("file://" + str(self.f.home / "Pictures/with%20space.png"), self.f.home)
        self.assertEqual(ext, ".png", why)
        # GIF is accepted as a still
        self.f.write("Pictures/a.gif", b"GIF89a" + b"\x00" * 32, binary=True)
        self.assertEqual(sync.check_image(str(self.f.home / "Pictures/a.gif"), self.f.home)[1], ".gif")
        # live query: only for the compositor we are running under, and only when no config answers
        saved = (sync.run_text, os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"))
        try:
            os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = "x"
            sync.run_text = lambda argv, timeout=3: (": DP-1: 1920x1080, scale: 1, currently displaying: image: %s\n" % img) if argv[:2] == ["awww", "query"] else ""
            res = sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {})
            self.assertEqual(res.path, img)
            self.assertIn("awww query", res.how)
            self.assertFalse(sync.find_wallpaper("niri", self.f.home, self.f.cfg, {}).ok)       # not running under niri
            self.assertFalse(sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {"live_query": "no"}).ok)
        finally:
            sync.run_text = saved[0]
            if saved[1] is None:
                os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
            else:
                os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = saved[1]

    def test_explicit_config_beats_detection(self):
        img = self.wp("explicit.png")
        res = sync.find_wallpaper("niri", self.f.home, self.f.cfg, {"wallpaper_niri": str(img)})
        self.assertEqual(res.path, img)

    def test_wallpaper_from_state_file(self):
        img = self.wp("d.png")
        state = self.f.write("state.txt", "\n%s\n" % img)
        res = sync.find_wallpaper("hyprland", self.f.home, self.f.cfg, {"wallpaper_hyprland_from_file": str(state)})
        self.assertEqual(res.path, img)

    def test_explicit_bad_palette_does_not_fall_back(self):
        self.f.write(".local/state/quickshell/user/generated/colors.json", json.dumps(FLAT))
        bad = self.f.write("bad.json", "{not json")
        colors, mode, alt, src, notes = sync.find_palette(self.f.home, self.f.cfg, {}, str(bad), "auto")
        self.assertIsNone(colors)
        self.assertIn("not falling back", notes[0])

    def test_matugen_config_output_path_discovery(self):
        out = self.f.home / "gen" / "palette.json"
        self.f.write("gen/palette.json", json.dumps(FLAT))
        self.f.write(".config/matugen/config.toml",
                     '[templates.sddm]\ninput_path = "x"\noutput_path = "%s"\n[templates.other]\noutput_path = "~/x.css"\n' % out)
        colors, mode, alt, src, notes = sync.find_palette(self.f.home, self.f.cfg, {}, None, "auto")
        self.assertEqual(colors["primary"], "d0bcff")
        self.assertIn("Matugen", src)


class PublishTests(unittest.TestCase):
    def setUp(self):
        self.f = Fixture()
        self.f.write("Pictures/n.png", PNG, binary=True)
        self.f.write("Pictures/h.jpg", JPG, binary=True)
        self.f.write(".local/state/quickshell/user/generated/colors.json", json.dumps(FLAT))
        self.f.write(".config/niri/config.kdl", 'spawn-at-startup "swaybg" "-i" "%s"\n' % (self.f.home / "Pictures/n.png"))
        self.f.write(".config/hypr/hyprpaper.conf", "wallpaper = ,%s\n" % (self.f.home / "Pictures/h.jpg"))

    def tearDown(self):
        self.f.cleanup()

    def test_output_format_and_permissions(self):
        code, out, err = self.f.run()
        self.assertEqual(code, 0, err)
        conf = self.f.conf()
        self.assertIn("[General]", conf)
        self.assertIn("color_primary=xd0bcff", conf)
        self.assertIn("scheme_mode=dark", conf)
        self.assertNotIn("#", conf.replace("# Generated by", ""))       # no '#' inside values
        self.assertEqual(stat.S_IMODE((self.f.state / "theme.conf.user").stat().st_mode), 0o644)
        self.assertEqual(stat.S_IMODE((self.f.state / "wallpapers/niri.png").stat().st_mode), 0o644)
        self.assertEqual(stat.S_IMODE((self.f.state).stat().st_mode), 0o755)

    def test_idempotent_wallpaper_not_rewritten(self):
        self.f.run()
        target = self.f.state / "wallpapers/niri.png"
        before = target.stat().st_mtime_ns
        self.f.run()
        self.assertEqual(target.stat().st_mtime_ns, before)

    def test_stale_wallpaper_removed_and_no_leftover_tmp(self):
        self.f.run()
        (self.f.home / ".config/niri/config.kdl").write_text("// nothing here\n")
        code, out, err = self.f.run()
        self.assertEqual(code, 3)                      # niri unresolved -> reported
        names = sorted(p.name for p in (self.f.state / "wallpapers").iterdir())
        self.assertEqual(names, ["hyprland.jpg"])
        self.assertNotIn("wallpaper_niri", self.f.conf())

    def test_dry_run_writes_nothing(self):
        code, out, err = self.f.run("--dry-run")
        self.assertEqual(code, 0)
        self.assertFalse(self.f.state.exists())

    def test_missing_palette_still_publishes_wallpapers_and_returns_3(self):
        (self.f.home / ".local/state/quickshell/user/generated/colors.json").unlink()
        code, out, err = self.f.run()
        self.assertEqual(code, 3)
        self.assertIn("NOT FOUND", err)
        conf = self.f.conf()
        self.assertNotIn("color_primary", conf)
        self.assertIn("wallpaper_hyprland=", conf)

    def test_opposite_scheme_is_derived_and_published(self):
        code, out, err = self.f.run()
        conf = self.f.conf()
        self.assertIn("alt_scheme_mode=light", conf)
        self.assertIn("alt_source=derived", conf)
        for role in ("surface", "on_surface", "primary", "on_primary"):
            self.assertIn("alt_color_%s=x" % role, conf)
        values = dict(line.split("=", 1) for line in conf.splitlines() if line.startswith("alt_color_"))
        surface, on_surface = values["alt_color_surface"][1:], values["alt_color_on_surface"][1:]
        self.assertGreater(sync.contrast_ratio(surface, on_surface), 7)          # readable light scheme
        self.assertGreater(sync.hex_to_lab(surface)[0], 90)                      # and really light
        self.assertIn("day/night", out)

    def test_both_schemes_in_source_are_used_exactly(self):
        both = {"is_dark_mode": True, "colors": {
            "dark": {"primary": "#aaaaaa", "on_primary": "#111111", "surface": "#101010", "on_surface": "#eeeeee"},
            "light": {"primary": "#555555", "on_primary": "#ffffff", "surface": "#fafafa", "on_surface": "#111111"}}}
        self.f.write(".local/state/quickshell/user/generated/colors.json", json.dumps(both))
        self.f.run()
        conf = self.f.conf()
        self.assertIn("alt_source=exact", conf)
        self.assertIn("alt_color_primary=x555555", conf)
        self.assertIn("color_primary=xaaaaaa", conf)

    def test_retone_keeps_hue_and_hits_requested_tone(self):
        light = sync.retone("80d4e1", 40)
        self.assertAlmostEqual(sync.hex_to_lab(light)[0], 40, delta=1.5)
        # hue stays in the cyan family (a* negative, b* negative for this teal)
        L, a, b = sync.hex_to_lab(light)
        self.assertLess(a, 0)
        self.assertEqual(sync.retone("123456", 0), "000000")
        self.assertEqual(sync.retone("123456", 100), "ffffff")

    def test_black_text_palette_is_repaired_and_reported(self):
        bad = dict(FLAT, on_surface="#000000", surface="#0f1417", on_primary="#d0bcff", primary="#d0bcff")
        self.f.write(".local/state/quickshell/user/generated/colors.json", json.dumps(bad))
        code, out, err = self.f.run()
        self.assertIn("repaired: on_surface #000000", out)
        self.assertIn("repaired: on_primary", out)
        self.assertEqual(code, 3)
        values = dict(line.split("=", 1) for line in self.f.conf().splitlines() if line.startswith("color_"))
        on_surface, surface = values["color_on_surface"][1:], values["color_surface"][1:]
        self.assertGreaterEqual(sync.contrast_ratio(on_surface, surface), 7)                 # now readable
        self.assertNotEqual(on_surface, "000000")
        self.assertGreaterEqual(sync.contrast_ratio(values["color_on_primary"][1:], values["color_primary"][1:]), 4.5)

    def test_missing_roles_are_filled_with_the_right_tones(self):
        full, repairs = sync.finalize_scheme({"primary": "80d4e1", "on_primary": "00363d", "surface": "0f1417", "on_surface": "dee3e6"}, "dark")
        for role in sync.ROLES:
            self.assertIn(role, full)
        self.assertAlmostEqual(sync.hex_to_lab(full["surface_container_high"])[0], 17, delta=1.5)
        self.assertAlmostEqual(sync.hex_to_lab(full["primary_container"])[0], 30, delta=1.5)
        self.assertEqual(full["error"], "ffb4ab")
        self.assertEqual(repairs, [])                       # nothing needed repairing, only filling

    def test_good_palette_is_left_alone(self):
        good = {"primary": "80d4e1", "on_primary": "00363d", "surface": "0f1417", "on_surface": "dee3e6", "on_surface_variant": "bfc8cb"}
        full, repairs = sync.finalize_scheme(good, "dark")
        self.assertEqual(repairs, [])
        self.assertEqual(full["on_surface"], "dee3e6")

    def test_manual_overrides_forwarded(self):
        cfgfile = self.f.write(".config/sddm-pixel-bubble/sync.conf", "clock_format = 12\nfont_family = Inter\n")
        code, out, err = self.f.run("--config", str(cfgfile))
        self.assertIn("clock_format=12", self.f.conf())
        self.assertIn("font_family=Inter", self.f.conf())

    def test_state_dir_missing_parent_unwritable_is_fatal(self):
        code, out, err = self.f.run("--state-dir", "/proc/definitely/not/writable")
        self.assertEqual(code, 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
