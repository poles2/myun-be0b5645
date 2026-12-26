#!/usr/bin/env python3
"""GTK 3 interface for MYUN's local read-only audits."""

from __future__ import annotations

import shutil
import subprocess
import threading
from pathlib import Path

try:
    import gi
except ImportError as error:
    raise SystemExit(
        "Brak PyGObject. Zainstaluj python3-gi oraz gir1.2-gtk-3.0."
    ) from error

try:
    gi.require_version("Gtk", "3.0")
except ValueError as error:
    raise SystemExit(
        "Brak GTK 3. Zainstaluj pakiet gir1.2-gtk-3.0."
    ) from error
from gi.repository import Gdk, GLib, Gtk


ACTIONS = (
    ("Skan jednorazowy", "--scan-once"),
    ("Audyt bezpieczeństwa", "--security-check"),
    ("Audyt systemu", "--system-audit"),
    ("Audyt zapory", "--firewall-audit"),
    ("Audyt integralności", "--integrity-audit"),
    ("Audyt autostartu", "--startup-audit"),
    ("Przegląd logowań SSH", "--intrusion-check"),
    ("Porty nasłuchujące", "--listening-audit"),
    ("Audyt procesów", "--process-audit"),
    ("Audyt DNS i hosts", "--dns-audit"),
    ("Połączenia IP", "--ip-scan"),
    ("Audyt podatności", "--vuln-scan"),
    ("Inwentaryzacja Windows", "--windows-scan"),
    ("Audyt Androida", "--android-scan"),
    ("Audyt macOS", "--mac-scan"),
)


class MyunWindow(Gtk.Window):
    def __init__(self) -> None:
        super().__init__(title="MYUN | Audyty bezpieczeństwa")
        self.set_default_size(900, 680)
        self.set_border_width(18)
        self.get_style_context().add_class("myun-window")
        self.install_theme()
        self.script_path = Path(__file__).with_name("myun.sh")
        self.bash_path = shutil.which("bash")
        self.buttons: list[Gtk.Button] = []

        titlebar = Gtk.HeaderBar()
        titlebar.set_show_close_button(False)
        titlebar.set_title("MYUN · Audyty bezpieczeństwa")
        titlebar.get_style_context().add_class("myun-titlebar")
        window_controls = Gtk.Box(spacing=7)
        for name, callback in (
            ("close", self.close_window),
            ("minimize", self.minimize_window),
            ("maximize", self.toggle_maximize),
        ):
            control = Gtk.Button()
            control.set_size_request(14, 14)
            control.get_style_context().add_class("window-control")
            control.get_style_context().add_class(f"window-control-{name}")
            control.set_tooltip_text(name.capitalize())
            control.connect("clicked", callback)
            window_controls.pack_start(control, False, False, 0)
        titlebar.pack_start(window_controls)
        self.set_titlebar(titlebar)

        layout = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        layout.get_style_context().add_class("myun-layout")
        self.add(layout)

        heading = Gtk.Label()
        heading.set_markup("<span size='x-large' weight='bold'>MYUN</span>")
        heading.set_xalign(0)
        heading.get_style_context().add_class("myun-title")
        layout.pack_start(heading, False, False, 0)

        description = Gtk.Label(
            label=(
                "Lokalne audyty w trybie tylko do odczytu. "
                "Wybierz kontrolę, aby wyświetlić raport."
            )
        )
        description.set_xalign(0)
        description.set_line_wrap(True)
        description.get_style_context().add_class("myun-description")
        layout.pack_start(description, False, False, 0)

        actions = Gtk.Grid(column_spacing=8, row_spacing=8)
        layout.pack_start(actions, False, False, 0)
        for index, (label, command) in enumerate(ACTIONS):
            button = Gtk.Button(label=label)
            button.set_hexpand(True)
            button.get_style_context().add_class("scan-button")
            button.connect("clicked", self.start_scan, command, label)
            actions.attach(button, index % 3, index // 3, 1, 1)
            self.buttons.append(button)

        status_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.status = Gtk.Label(label="Gotowy")
        self.status.set_xalign(0)
        self.status.get_style_context().add_class("myun-status")
        status_row.pack_start(self.status, True, True, 0)
        clear_button = Gtk.Button(label="Wyczyść wynik")
        clear_button.get_style_context().add_class("clear-button")
        clear_button.connect("clicked", self.clear_output)
        status_row.pack_end(clear_button, False, False, 0)
        layout.pack_start(status_row, False, False, 0)

        self.output = Gtk.TextView()
        self.output.set_editable(False)
        self.output.set_cursor_visible(False)
        self.output.set_monospace(True)
        self.output.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.output.get_style_context().add_class("audit-output")
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.AUTOMATIC)
        scroll.get_style_context().add_class("audit-frame")
        scroll.add(self.output)
        layout.pack_start(scroll, True, True, 0)

        self.connect("destroy", Gtk.main_quit)

    def install_theme(self) -> None:
        self.css_provider = Gtk.CssProvider()
        self.css_provider.load_from_data(
            b"""
            window.myun-window {
                background-color: #0b1220;
                color: #e2e8f0;
            }
            headerbar.myun-titlebar {
                background-image: none;
                background-color: #111827;
                color: #e2e8f0;
                border-bottom: 1px solid #334155;
                box-shadow: none;
            }
            headerbar.myun-titlebar .title {
                color: #d9f99d;
                font-weight: bold;
            }
            button.window-control {
                background-image: none;
                border: none;
                border-radius: 50%;
                min-width: 12px;
                min-height: 12px;
                padding: 0;
                box-shadow: none;
            }
            button.window-control-close {
                background-color: #ff5f57;
            }
            button.window-control-minimize {
                background-color: #febc2e;
            }
            button.window-control-maximize {
                background-color: #28c840;
            }
            button.window-control:hover {
                border: 1px solid rgba(255, 255, 255, 0.8);
            }
            .myun-title {
                color: #a3e635;
            }
            .myun-description {
                color: #94a3b8;
            }
            button.scan-button {
                background-image: none;
                background-color: #1a2e05;
                color: #d9f99d;
                border: 1px solid #65a30d;
                border-radius: 8px;
                padding: 10px;
                font-weight: bold;
            }
            button.scan-button:hover {
                background-color: #365314;
                border-color: #a3e635;
                color: #f7fee7;
            }
            button.scan-button:disabled {
                background-color: #1e293b;
                color: #64748b;
                border-color: #334155;
            }
            button.clear-button {
                background-image: none;
                background-color: #1e293b;
                color: #cbd5e1;
                border: 1px solid #475569;
                border-radius: 6px;
                padding: 7px 12px;
            }
            button.clear-button:hover {
                background-color: #334155;
                color: #ffffff;
            }
            .myun-status {
                color: #a3e635;
                font-weight: bold;
            }
            scrolledwindow.audit-frame {
                border: 1px solid #334155;
                border-radius: 8px;
            }
            scrollbar trough {
                background-color: #111827;
                border-radius: 8px;
            }
            scrollbar slider {
                background-color: #65a30d;
                border: 1px solid #a3e635;
                border-radius: 8px;
                min-width: 10px;
                min-height: 10px;
            }
            scrollbar slider:hover {
                background-color: #a3e635;
            }
            textview.audit-output,
            textview.audit-output text {
                background-color: #020617;
                color: #b6ff00;
            }
            """
        )
        screen = Gdk.Screen.get_default()
        if screen is not None:
            Gtk.StyleContext.add_provider_for_screen(
                screen,
                self.css_provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
            )

    def close_window(self, _button: Gtk.Button) -> None:
        self.destroy()

    def minimize_window(self, _button: Gtk.Button) -> None:
        self.iconify()

    def toggle_maximize(self, _button: Gtk.Button) -> None:
        if self.is_maximized():
            self.unmaximize()
        else:
            self.maximize()

    def start_scan(self, _button: Gtk.Button, command: str, label: str) -> None:
        if not self.bash_path:
            self.status.set_text("Nie znaleziono Bash. Zainstaluj Bash lub uruchom w WSL.")
            return
        if not self.script_path.is_file():
            self.status.set_text(f"Nie znaleziono skryptu: {self.script_path}")
            return

        for button in self.buttons:
            button.set_sensitive(False)
        self.status.set_text(f"Uruchamiam: {label}…")
        self.output.get_buffer().set_text("")
        threading.Thread(
            target=self.run_scan,
            args=(command, label),
            daemon=True,
        ).start()

    def run_scan(self, command: str, label: str) -> None:
        try:
            result = subprocess.run(
                [self.bash_path, str(self.script_path), command],
                cwd=str(self.script_path.parent),
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
                errors="replace",
                check=False,
            )
            output = result.stdout or "Brak wyników."
            exit_code = result.returncode
        except OSError as error:
            output = f"Nie udało się uruchomić audytu: {error}"
            exit_code = 1

        GLib.idle_add(self.finish_scan, label, output, exit_code)

    def finish_scan(self, label: str, output: str, exit_code: int) -> bool:
        self.output.get_buffer().set_text(output)
        result = "zakończony" if exit_code == 0 else f"zakończony kodem {exit_code}"
        self.status.set_text(f"{label}: {result}")
        for button in self.buttons:
            button.set_sensitive(True)
        return GLib.SOURCE_REMOVE

    def clear_output(self, _button: Gtk.Button) -> None:
        self.output.get_buffer().set_text("")
        self.status.set_text("Gotowy")


def main() -> None:
    window = MyunWindow()
    window.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
