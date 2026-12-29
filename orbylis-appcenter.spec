
Name:           orbylis-appcenter
Version:        27.0
Release:        %autorelease -b 28
Summary:        Software, the Orbylis Desktop app store (from elementary AppCenter)
License:        GPL-3.0-or-later
URL:            https://github.com/orbylis/orbylis-appcenter
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  sassc
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  pkgconfig(appstream)
BuildRequires:  pkgconfig(dbus-1)
BuildRequires:  pkgconfig(flatpak)
BuildRequires:  pkgconfig(gee-0.8)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(granite-9) >= 9.0.0
BuildRequires:  pkgconfig(marble-9)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(json-glib-1.0)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(libportal)
BuildRequires:  pkgconfig(libportal-gtk4)
BuildRequires:  pkgconfig(libsoup-3.0)
BuildRequires:  pkgconfig(libxml-2.0)
BuildRequires:  pkgconfig(polkit-gobject-1)

Requires:       flatpak

BuildRequires:  dbus-daemon
BuildRequires:  xorg-x11-server-Xvfb

%description
appcenter Orbylis: Flatpak-only (no PackageKit/RPM); firmware is handled by
Settings. It originated at elementary OS
(https://github.com/elementary/appcenter), has been heavily modified and is now
maintained by Orbylis Desktop.

%prep
%autosetup

%build
%meson -Dcurated=true -Dpayments=false -Druntime_name=org.orbylis.Platform
%meson_build

%install
%meson_install
%find_lang org.orbylis.software

%check
# as the repositories' CI runs them: a virtual X display, no accessibility bus, software rendering
export LANG=C.UTF-8 NO_AT_BRIDGE=1 GTK_A11Y=none GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GDK_BACKEND=x11
export XDG_RUNTIME_DIR="$(mktemp -d)"
xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs --timeout-multiplier 3

%files -f org.orbylis.software.lang
%license COPYING
%config(noreplace) %{_sysconfdir}/org.orbylis.software/
%{_bindir}/org.orbylis.software
%{_libexecdir}/orbylis-software-repair
%{_datadir}/applications/org.orbylis.software.desktop
%{_datadir}/dbus-1/services/org.orbylis.software.service
%{_datadir}/glib-2.0/schemas/org.orbylis.software.gschema.xml
%{_datadir}/gnome-shell/
%{_datadir}/icons/hicolor/128x128/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/128x128@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/16x16/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/16x16@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/24x24/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/24x24@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/32x32/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/32x32@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/48x48/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/48x48@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/64x64/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/64x64@2/apps/org.orbylis.software.svg
%{_datadir}/icons/hicolor/symbolic/apps/org.orbylis.software-symbolic.svg
%{_metainfodir}/org.orbylis.software.metainfo.xml
%{_datadir}/polkit-1/actions/org.orbylis.software.policy

%changelog
%autochangelog
