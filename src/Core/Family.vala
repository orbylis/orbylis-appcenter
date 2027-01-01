/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2026 Orbylis Desktop
 */

[DBus (name = "org.orbylis.Family1")]
private interface AppCenterCore.FamilyService : Object {
    public signal void requests_changed ();
    public abstract async bool can_ask () throws GLib.Error;
    public abstract async HashTable<string, string> get_age_filter () throws GLib.Error;
    public abstract async void ask_install (string app_ref, string remote) throws GLib.Error;
    public abstract async void ask_install_addons (string app_ref, string remote, string[] addons) throws GLib.Error;
    public abstract async string get_requests () throws GLib.Error;
}

/* For an account a parent supervises, installing an app is asking for it: the family service (orbylis-family) sends
 * the request and installs the app once a parent approves. */
public class AppCenterCore.Family : Object {
    /* `supervised` or a request's state changed */
    public signal void changed ();

    public bool supervised { get; private set; default = false; }
    /* The account's age rating limit as OARS values, empty without one */
    private HashTable<string, string> age_filter = new HashTable<string, string> (str_hash, str_equal);

    private FamilyService? service = null;
    private HashTable<string, string> states = new HashTable<string, string> (str_hash, str_equal);

    /* Whether the service has answered, or turned out to be missing */
    private bool loaded = false;
    private signal void finished_loading ();

    private static Family? instance = null;
    public static unowned Family get_default () {
        if (instance == null) {
            instance = new Family ();
        }
        return instance;
    }

    private Family () {
        connect_service.begin ();
    }

    /* `supervised` can be trusted once this returns, which matters to a request that started the program */
    public async void load () {
        if (loaded) {
            return;
        }

        var id = finished_loading.connect (() => Idle.add (load.callback));
        yield;
        disconnect (id);
    }

    private async void connect_service () {
        yield find_service ();
        loaded = true;
        finished_loading ();
    }

    private async void find_service () {
        try {
            var proxy = yield Bus.get_proxy<FamilyService> (BusType.SYSTEM, "org.orbylis.Family1",
                                                            "/org/orbylis/Family1",
                                                            DBusProxyFlags.DO_NOT_AUTO_START);
            if (((DBusProxy) proxy).g_name_owner == null) {
                return;
            }
            service = proxy;
            proxy.requests_changed.connect (() => update.begin ());
            yield update ();
        } catch (GLib.Error e) {
            debug ("No family service: %s", e.message);
        }
    }

    private async void update () {
        try {
            supervised = yield service.can_ask ();
            age_filter = yield service.get_age_filter ();
            var parser = new Json.Parser ();
            parser.load_from_data (yield service.get_requests ());
            var found = new HashTable<string, string> (str_hash, str_equal);
            foreach (var element in parser.get_root ().get_array ().get_elements ()) {
                var request = element.get_object ().get_object_member ("request");
                if (!request.get_boolean_member ("incoming") && request.get_string_member ("kind") == "install") {
                    var state = request.get_string_member ("state");
                    var addons = request.get_string_member_with_default ("addons", "");
                    foreach (unowned var addon in addons.split (" ")) {
                        found[addon] = state;
                    }
                    // Asking for add-ons of an installed app says nothing about the app
                    if (request.get_string_member_with_default ("upgrade", "") != "addons") {
                        found[request.get_string_member ("detail")] = state;
                    }
                }
            }
            states = found;
        } catch (GLib.Error e) {
            debug ("Could not read the requests: %s", e.message);
        }
        changed ();
    }

    /* Whether an app can get round the account's website filter (a browser with its own DNS settings). The Orbylis remote
     * says so in the app's AppStream data. */
    public bool bypasses_website_filter (AppStream.Component component) {
        return component.get_custom_value ("org.orbylis.bypasses-parental-controls") != null;
    }

    /* Whether any of an app's content is stronger than the account's age rating limit allows */
    public bool is_above_age_limit (AppStream.Component component) {
        unowned var rating = component.get_content_rating ("oars-1.1") ?? component.get_content_rating ("oars-1.0");
        if (rating == null) {
            return false;
        }
        foreach (unowned var id in rating.get_rating_ids ()) {
            unowned var allowed = age_filter[id];
            if (allowed != null && rating.get_value (id) > AppStream.ContentRatingValue.from_string (allowed)) {
                return true;
            }
        }
        return false;
    }

    /* "" if the app has not been asked for, else "waiting", "approved", "done", "declined" or "failed" */
    public string state_of (string app_ref) {
        return states[app_ref] ?? "";
    }

    /* `addons` are the refs of add-ons asked for with the app, or alone when the app is installed */
    public async void ask (string app_ref, string remote, string[] addons = {}) throws GLib.Error {
        if (addons.length == 0) {
            yield service.ask_install (app_ref, remote);
        } else {
            yield service.ask_install_addons (app_ref, remote, addons);
        }
        yield update ();
    }
}
