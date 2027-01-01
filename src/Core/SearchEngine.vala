/*
 * SPDX-FileCopyrightText: 2024 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Authored by: Leonhard Kargl <leo.kargl@proton.me>
 */

public class AppCenterCore.SearchEngine : Object {
    public ListModel results { get; private set; }

    private ListStore packages;
    private AppStream.Pool pool;

    private string[] query;
    private AppStream.Category? category;

    public SearchEngine (Package[] packages, AppStream.Pool pool) {
        var unique_packages = new Gee.HashMap<string, Package> ();
        foreach (var package in packages) {
            if (package.is_hidden) {
                continue;
            }

            var package_component_id = package.normalized_component_id;
            if (unique_packages.has_key (package_component_id)) {
                if (score (package) > score (unique_packages[package_component_id])) {
                    unique_packages[package_component_id] = package;
                }
            } else {
                unique_packages[package_component_id] = package;
            }
        }

        this.packages.splice (0, 0, unique_packages.values.to_array ());
        this.pool = pool;
    }

    // An add-on of the same name from another source stands in only while its app isn't installed
    private static int score (Package package) {
        var usable = package.kind == ADDON && FlatpakBackend.get_default ().is_addon_app_installed (package);
        return package.origin_score + (usable ? 100 : 0);
    }

    private Gtk.FilterListModel filter_model;

    /* The results of the last search are all in */
    public signal void finished ();

    construct {
        packages = new ListStore (typeof (Package));

        filter_model = new Gtk.FilterListModel (packages, new Gtk.CustomFilter ((obj) => {
            var package = (Package) obj;

            if (category != null && !package.component.is_member_of_category (category)) {
                return false;
            }

            if (package.kind == ADDON && !FlatpakBackend.get_default ().is_addon_app_installed (package)) {
                return false;
            }

            return ((Package) obj).matches_search (query) > 0;
        })) {
            incremental = true
        };

        var sort_model = new Gtk.SortListModel (filter_model, new Gtk.CustomSorter ((obj1, obj2) => {
            var package1 = (Package) obj1;
            var package2 = (Package) obj2;
            return (int) (package2.cached_search_score - package1.cached_search_score);
        }));

        results = sort_model;

        filter_model.notify["pending"].connect (() => {
            if (filter_model.pending == 0) {
                finished ();
            }
        });
    }

    public void search (string query, AppStream.Category? category) {
        this.query = pool.build_search_tokens (query);
        this.category = category;
        packages.items_changed (0, packages.n_items, packages.n_items);
        if (filter_model.pending == 0) {
            finished ();
        }
    }

    /**
     * This should be called if the engine is no longer needed.
     * We need this because thanks to how vala sets delegates we get a reference cycle,
     * where the filter and sorter keep a reference on us and we on them.
     * Setting results to null will free them and they will in turn free us.
     * https://gitlab.gnome.org/GNOME/vala/-/issues/957
     */
    public void cleanup () {
        results = null;
    }
}
