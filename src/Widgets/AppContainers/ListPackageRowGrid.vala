/*
 * SPDX-FileCopyrightText: 2014-2025 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Authored by: Corentin Noël <corentin@elementary.io>
 */

public class AppCenter.Widgets.ListPackageRowGrid : Granite.Bin {
    public AppCenterCore.Package package { get; construct; }

    public ListPackageRowGrid (AppCenterCore.Package package) {
        Object (package: package);
    }

    class construct {
        set_css_name ("package-row-grid");
    }

    private Gtk.Grid grid;
    private AppCenter.ActionStack action_stack;

    private AppCenterCore.Package? offered_with = null;
    private Gtk.Box choice_box;
    private Gtk.CheckButton choice_check;
    private AppCenter.Widgets.SizeLabel choice_size;
    private bool size_asked = false;

    // For an add-on on its app's page: while the app isn't installed, a box to install it along with the app takes the
    // place of its own button. For a supervised account the ticked add-ons are part of what a parent is asked for
    public void offer_with (AppCenterCore.Package app) {
        offered_with = app;

        choice_check = new Gtk.CheckButton () {
            tooltip_text = _("Install with %s").printf (app.name),
            valign = CENTER
        };

        choice_size = new AppCenter.Widgets.SizeLabel () {
            valign = CENTER
        };

        choice_box = new Gtk.Box (HORIZONTAL, 12);
        choice_box.append (choice_size);
        choice_box.append (choice_check);
        grid.attach (choice_box, 3, 0, 1, 2);

        // Methods, not lambdas: the app outlives this row and must not keep it alive
        choice_check.toggled.connect (on_choice_toggled);
        app.notify["state"].connect (on_state_changed);
        package.notify["state"].connect (on_state_changed);
        AppCenterCore.Family.get_default ().changed.connect (on_state_changed);
        update_choice ();
    }

    private void on_choice_toggled () {
        // Ticked to show what a parent was asked for: not a new choice
        if (choice_check.sensitive) {
            offered_with.choose_addon (package, choice_check.active);
        }
    }

    private static string ref_of (AppCenterCore.Package of) {
        var flatpak_package = of as AppCenterCore.FlatpakPackage;
        var bundle = flatpak_package != null
            ? flatpak_package.component.get_bundle (AppStream.BundleKind.FLATPAK) : null;
        return bundle != null ? bundle.get_id () : "";
    }

    private void on_state_changed () {
        Idle.add (() => {
            update_choice ();
            return Source.REMOVE;
        });
    }

    private void update_choice () {
        var choosing = offered_with.state == AppCenterCore.Package.State.NOT_INSTALLED
            && !package.installed;
        choice_box.visible = choosing;
        action_stack.visible = !choosing && !package.is_local;

        if (!choosing) {
            return;
        }

        // The choice is spent once an install starts, whether or not that install succeeded
        var family = AppCenterCore.Family.get_default ();
        var waiting = family.supervised && family.state_of (ref_of (offered_with)) == "waiting";
        choice_check.sensitive = !waiting;
        choice_check.active = offered_with.is_addon_chosen (package)
            || waiting && family.state_of (ref_of (package)) == "waiting";

        if (!size_asked) {
            size_asked = true;
            load_choice_size.begin ();
        }
    }

    private async void load_choice_size () {
        var plan = yield package.get_install_plan ();
        choice_size.set_sizes (plan.own_size, 0);
    }

    construct {
        var app_icon = new AppIcon (48) {
            package = package
        };

        action_stack = new ActionStack (package) {
            show_open = false
        };

        var package_name = new Gtk.Label (package.name) {
            ellipsize = END,
            lines = 2,
            max_width_chars = 1,
            valign = Gtk.Align.END,
            wrap = true,
            xalign = 0
        };
        package_name.add_css_class ("title-3");

        var package_summary = new Gtk.Label (package.get_summary ()) {
            ellipsize = END,
            hexpand = true,
            lines = 2,
            max_width_chars = 1,
            valign = Gtk.Align.START,
            width_chars = 20,
            wrap = true,
            xalign = 0
        };
        package_summary.add_css_class (Granite.CssClass.DIM);

        if (package.is_local) {
            action_stack.visible = false;
        }

        grid = new Gtk.Grid () {
            column_spacing = 12
        };
        grid.attach (app_icon, 0, 0, 1, 2);
        grid.attach (package_name, 1, 0);
        grid.attach (package_summary, 1, 1);
        grid.attach (action_stack, 2, 0, 1, 2);

        child = grid;
    }
}
