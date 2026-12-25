# $Id: smeserver-openvpn-bridge.spec,v 1.17 2024/09/06 01:23:30 terryfage Exp $
# Authority: vip-ire
# Name: Daniel Berteaud

Summary: OpenVPN, a strong VPN solution build over SSL, pre-configured for bridge mode
%define name smeserver-openvpn-bridge
Name: %{name}
%define version 2.1
%define release 30
Version: %{version}
Release: %{release}%{?dist}
License: GPL
Group: Networking/Remote access
Source: %{name}-%{version}.tar.xz


BuildRoot: /var/tmp/%{name}-%{version}-%{release}-buildroot
BuildArchitectures: noarch

BuildRequires: smeserver-devtools

Provides: perl(esmith::FormMagick::Panel::openvpnbridge)
Requires: smeserver-base
Requires: openvpn
Requires: perl(esmith::PHPKI::OpenVPN)
Requires: smeserver-bridge-interface
Requires: perl(Net::OpenVPN::Manage)
Obsoletes: smeserver-openvpn-bridge-fws
Obsoletes: smeserver-openvpn-bridge.fws

%package -n perl-esmith-PHPKI-OpenVPN
Summary: Perl module for OpenVPN bridge PHPKI integration
Group: Development/Libraries
Requires: smeserver-phpki
Requires: perl(esmith::PHPKI)

%description -n perl-esmith-PHPKI-OpenVPN
Perl module esmith::PHPKI::OpenVPN for OpenVPN bridge
certificate management and client configuration generation.

%description
This package contains all the needed scripts and templates
to have a full working openvpn server running in bridge mode.

%changelog
* Fri Dec 25 2026 Jean-Philippe Pialasse <jpp@koozali.org> 2.1-30.sme
- fix date display [SME: 10913]

* Wed Dec 23 2026 Jean-Philippe Pialasse <jpp@koozali.org> 2.1-29.sme
- add tls-crypt support with per-connection selection [SME: 13885]
- add PHPKI integration with new sub-package perl-esmith-PHPKI-OpenVPN [SME: 13929]
- add user association for VPN configurations [SME: 13930]
- add independent user panel (Openvpnbridgeuser controller) [SME: 13930]
  can display a full configuration including certificates if available
- fix relative URLs in templates (openvpnbridge/config instead of /openvpnbridge/config)
- fix few routes
- create perl esmith::PHPKI::OpenVPN

* Sun Dec 13 2026 Jean-Philippe Pialasse <jpp@koozali.org> 2.1-28.sme
- cleanup remove sm1
- fix access to status variable

* Sun Dec 06 2026 Jean-Philippe Pialasse <jpp@koozali.org> 2.1-27.sme
- use Mistral AI Vibe coding to create Mojolicious smanager panel [SME: 13889]
  ported from FormMagick CGI to SrvMngr::Controller::Openvpnbridge
  translations using gettext .po 

* Tue May 12 2026 Jean-Philippe Pialasse <jpp@koozali.org> 2.1-26.sme
- set default Cipher to AES-256-GCM [SME: 13124]
- LZO disabled by default [SME: 13122]
- ns-cert-type server to remote-cert-tls server [SME: 12500]
- dns resolution in jail

* Sun Sep 08 2024 fix-e-smith-pkg.sh by Trevor Batley <trevor@batley.id.au> 2.1-25.sme
- Fix e-smith references in smeserver-openvpn-bridge [SME: 12732]

* Sat Sep 07 2024 cvs2git.sh aka Brian Read <brianr@koozali.org> 2.1-24.sme
- Roll up patches and move to git repo [SME: 12338]

* Sat Sep 07 2024 BogusDateBot
- Eliminated rpmbuild "bogus date" warnings due to inconsistent weekday,
  by assuming the date is correct and changing the weekday.

* Fri Sep 06 2024 Terry Fage <terry@fage.id.au> 2.1-23.sme
- apply locale 2024-09-06.patch

* Wed Nov 23 2022 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-22.sme
- log to dedicated file [SME: 12242]
- use locale timezone for logging [SME: 6155]

* Fri Nov 11 2022 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-19.sme
- apply locale 2022-11-1 patch

* Sat Jul 30 2022 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-18.sme
- add Provides perl(esmith::FormMagick::Panel::openvpnbridge)

* Sat Jul 30 2022 Brian Read <brianr@bjsystems.co.uk> 2.1-17.sme
- Re-build and link to latest devtools [SME: 11997]

* Sat Jul 23 2022 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-16.sme
- add to core backup [SME: 12018]

* Wed Sep 08 2021 Terry Fage <terry.fage@gmail.com> 2.1-15.sme
- apply locale 2021-09-08 patch

* Mon Aug 23 2021 Terry Fage <terry.fage@gmail.com> 2.1-14.sme
- apply locale 2021-08-23 patch

* Wed Mar 31 2021 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-13.sme
- default AES-128-CBC and SHA256 fix [SME: 11335]
- better frist screen with information on link and hnac and cipher
- better client default configuration with embded shared key and CAcert
- migrate cipher to Cipher like routed and s2s usage
- HMAC and Cipher are accessible to change using the manager.
- Re-build and link to latest devtools typos in translations [SME: 6647]

* Tue Mar 23 2021 Jean-Philippe Pialasse <tests@pialasse.com> 2.1-12.sme
- Re-build and link to latest devtools permisison issue on private keys [SME: 11335]
- rework unit file
  avoid failure, add ncp cipher, add loging status
- add default cipher  AES-256-CBC - if issue with older clients < 2.4
  it is advised to set it to 'auto' or BF-CBC 

* Thu Feb 04 2021 Brian Read <brianr@bjsystems.co.uk> 2.1-11.sme
- Initial import to SME10 [SME: 11335]
- Add-in-systemd-startup

* Sat Dec 07 2019 SME Translation Server <translations@contribs.org> 2.1-10.sme
- apply locale 2019-12-07 patch

* Thu Nov 15 2018 John Crisp <jcrisp@safeandsoundit.co.uk> 2.1-9.sme
- Add option to enable/doisable PushRoute  [SME: 10547]

* Sat Dec 02 2017 SME Translation Server <translations@contribs.org> 2.1-8.sme
- apply locale 2017-12-02 patch

* Wed Feb 01 2017 Jean-Philipe Pialasse <tests@pialasse.com> 2.1-7.sme
- apply locale 2017-02-02.patch

* Sat May 7 2016 Daniel Berteaud <daniel@firewall-services.com> 2.1-6.sme
- Typo in en-us locale for the panel [SME: 9301]

* Wed Feb 10 2016 Daniel Berteaud <daniel@firewall-services.com> 2.1-5.sme
- Remove obsolete libpam.so symlink so AutoReqProv do not add a dep on i686
  pam

* Mon Feb 8 2016 Daniel Berteaud <daniel@firewall-services.com> 2.1-4.sme
- Create /etc/openvpn/bridge/dev/urandom [SME: 9238]

* Thu Aug 6 2015 Daniel Berteaud <daniel@firewall-services.com> 2.1-3.sme
- Add routes for s2s virtual IP

* Tue Feb 17 2015 Daniel Berteaud <daniel@firewall-services.com> 2.1-2.sme
- Apply locale 2015-02-17 patch

* Mon Nov 11 2013 Daniel B. <daniel@firewall-services.com> 2.1-1.sme
- Rebuild for SME9

* Sun Jul 14 2013 JP Pialasse <tests@pialasse.com> 2.0-50.sme
- apply locale 2013-07-14 patch

* Thu Jun 6 2013 Daniel B. <daniel@firewall-services.com> 2.0-49.sme
- Fix plugin directory for x86_64 [SME: 7658]

* Fri Mar 22 2013 Daniel B. <daniel@firewall-services.com> 2.0-48.sme
- Fix spelling in en-us panel [SME: 7507]

* Mon Oct 08 2012 Daniel B. <daniel@firewall-services.com> 2.0-47.sme
- Create a tmp dir (needed for openvpn 2.2.2)

* Tue Mar 20 2012 SME Translation Server <translations@contribs.org> 2.0-46.el6
- apply locale 2012-03-20 patch

* Wed Apr 27 2011 SME Translation Server <translations@contribs.org> 2.0-45.sme
- apply locale 2011-04-27 patch

* Sun Mar 06 2011 SME Translation Server <translations@contribs.org> 2.0-44.sme
- apply locale 2011-03-06 patch

* Thu Feb 17 2011 Daniel B. <daniel@firewall-services.com> 2.0-43.sme
- Fix a typo in the panel [SME: 6509]

* Tue Jan 25 2011 Daniel B. <daniel@firewall-services.com> 2.0-42.sme
- Stop disabling service on rpm removal (spec change only)

* Tue Jan 25 2011 Daniel B. <daniel@firewall-services.com> 2.0-41.sme
- Add comp-lzo option back into client conf file

* Tue Oct 26 2010 Daniel B. <daniel@firewall-services.com> 2.0-40.sme
- Add PassTOS DB key to enable/disable passtos
- Enhance routes push (work with s2s contrib)

* Tue Oct 19 2010  Daniel B. <daniel@firewall-services.com> 2.0-39.sme
- templates cleanup
- DB prop to disable local networks routes push to client

* Mon Jul 19 2010 Daniel B. <daniel@firewall-services.com> 2.0-38.sme
- apply locale 2010-07-19 patc

* Wed Jun 02 2010 Daniel B. <daniel@firewall-services.com> 2.0-37.sme
- apply locale 2010-06-02 patch
- use multilog timestamp

* Wed May 12 2010 Daniel B. <daniel@firewall-services.com> 2.0-36.sme
- Comment the passtos option as it's not supported on Windows

* Fri Apr 30 2010 Daniel B. <daniel@firewall-services.com> 2.0-35.sme
- add the passtos option
- push the comp-lzo option to the client
- apply locale 2010-04-29 patch

* Tue Mar 02 2010 SME Translation Server <translations@contribs.org> 2.0-34.sme
- apply locale 2010-03-02 patch

* Wed Nov 18 2009 Daniel B. <daniel@firewall-services.com> 2.0-33.sme
- code cleanup

* Tue Nov 17 2009 Daniel B. <daniel@firewall-services.com> 2.0-32.sme
- apply locale 2009-11-17 patch
- Fix CRL update on event (openvpn-bridge-update)

* Tue Oct 27 2009 SME Translation Server <translations@contribs.org> 2.0-31.sme
- apply locale 2009-10-27 patch

* Wed Oct 21 2009 Daniel B. <daniel@firewall-services.com> 2.0-30.sme
- apply locale 2009-10-21 patch

* Tue Sep 29 2009 Daniel B. <daniel@firewall-services.com> 2.0-29.sme
- Put tls-client directive in client config file even when additional TLS
  auth is disabled (required for the main TLS auth) [SME: 5495]
- apply locale 2009-09-28 patch

* Mon Aug 24 2009 SME Translation Server <translations@contribs.org> 2.0-28.sme
- apply locale 2009-08-24 patch

* Wed Jul 22 2009 Daniel B. <daniel@firewall-services.com> 2.0-27.sme
- apply locale 2009-07-22 patch

* Thu Jun 25 2009 Daniel B. <daniel@firewall-services.com> 2.0-26.sme
- expand config and restart the service when local networks are added
  or removed so the new routes are pushed

* Tue May 26 2009 Daniel B. <daniel@firewall-services.com> 2.0-25.sme
- apply locale 2009-05-26 patch

* Sun May 24 2009 Daniel B. <daniel@firewall-services.com> 2.0-24.sme
- apply locale 2009-05-24 patch

* Thu Apr 30 2009 Daniel B. <daniel@firewall-services.com> 2.0-23.sme
- apply local 2009-04-30 patch

* Mon Apr 27 2009 SME Translation Server <translations@contribs.org> 2.0-22.sme
- apply locale 2009-04-27 patch

* Tue Apr 14 2009 Daniel B. <daniel@firewall-services.com> [2.0-21]
- Fixe permissions on public directory (pub and ccd) which must be readable
  by everyone (especially user nobody)

* Sun Apr 12 2009 Daniel B. <daniel@firewall-services.com> [2.0-20]
- remove obsolete init scripts reset-openvpn and openvpn-bridge

* Wed Mar 18 2009 Daniel B. <daniel@firewall-services.com> [2.0-19]
- Do not add cipher directive in client configuration file if set to 'auto'

* Wed Mar 11 2009 Daniel B. <daniel@firewall-services.com> [2.0-18]
- Compatibility with openvpn 2.1 (detect plugin dir location) [SME: 5060]

* Mon Mar 09 2009 Daniel B. <daniel@firewall-services.com> [2.0-17]
- Add smeserver-bridge-interface as dependency
- Update spec description

* Tue Mar 03 2009 SME Translation Server [2.0-16]
- apply locale 2009-03-03 patch

* Tue Mar 03 2009 Jonathan Martens <smeserver-contribs@snetram.nl> [2.0-15]
- Fix some more errors in the en-us locale
- Remove tabs from SPEC file as some editors act weird with them, e.g. nano

* Tue Mar 03 2009 Jonathan Martens <smeserver-contribs@snetram.nl> [2.0-14]
- Fix some grammar errors in the en-us locale

* Tue Mar 03 2009 Jonathan Martens <smeserver-contribs@snetram.nl> [2.0-13]
- Fix a typo in the en-us locale

* Tue Mar 03 2009 Shad L. Lords <slords@mail.com> [2.0-12]
- Fix xml language tag to be correct

* Tue Mar 03 2009 Shad L. Lords <slords@mail.com> [2.0-11]
- Remove duplicate translations that break pootle

* Tue Mar 03 2009 Shad L. Lords <slords@mail.com> [2.0-10]
- Rename locale/en to locale/en-us to pootle works

* Tue Mar 03 2009 Daniel B. <daniel@firewall-services.com> [2.0-9]
- Apply locale patch fr 1
- Add e-smith-devtools as a build dependency

* Thu Jan 29 2009 Daniel B. <daniel@firewall-services.com> [2.0-8]
- Fix an error with the creation of the db

* Wed Jan 28 2009 Daniel B. <daniel@firewall-services.com> [2.0-7]
- Cleanly create openvpn-bridge db

* Fri Jan 16 2009 Daniel B. <daniel@firewall-services.com> [2.0-6]
- Just warn if openvpn db is missing
- Fix certificates check
- Warn if bridge service isn't enabled
- Configure the CRL update URL

* Mon Jan 12 2009 Daniel B. <daniel@firewall-services.com> [2.0-5]
- localization patch

* Mon Dec 22 2008 Daniel B. <daniel@firewall-services.com> [2.0-4]
- Add validate_common_name routine

* Fri Dec 19 2008 Daniel B. <daniel@firewall-services.com> [2.0-3]
- Added option configRequired (accept only certificate listed in the rules section)
- Clean config templates

* Tue Dec 16 2008 Daniel B. <daniel@firewall-services.com> [2.0-2]
- Add missing pull directive in client config

* Fri Dec 12 2008 Daniel B. <daniel@firewall-services.com> [2.0-1]
- Remove useless migrate fragment (now handled by the bridge package)

* Thu Dec 04 2008 Daniel B. <daniel@firewall-services.com> [2.0-0]
- The bridge stuff is now in a separated rpm
- Restarting the service doesn't cut the InternalInterface
  as the bridge isn't restarted
- Correct (truely this time) the bug with dhcpd looping
- Panel re-writen in FormMagick (much more simple now)
- Removed the certificate manager, now handled by phpki
- Real-time clients info using Net::OpenVPN::Manage
- Routes to local networks are pushed to clients

* Tue Feb 06 2007 Daniel Berteaud <daniel@firewall-services.com> [1.1-1]
- Bugs fixes (repported by Stephan Braunstein)
- corrections in the en language

* Tue Feb 06 2007 Daniel Berteaud <daniel@firewall-services.com> [1.1-0]
- panel enhancement
- little correction in the local file

* Mon Dec 11 2006 Daniel Berteaud <daniel@firewall-services.com> [1.0-3]
- correction of permissions on startup and shutdown scripts
- little correction in the local file

* Fri Dec 08 2006 Daniel Berteaud <daniel@firewall-services.com> [1.0-2]
- Added missing directory keys/bridge

* Wed Dec 06 2006 Daniel Berteaud <daniel@firewall-services.com> [1.0-1]
- Removed useless parameters from the panel (tap, br and localInf)
- Added a stop script (k20openvpn-bridge)
- panel renamed to openvpn-bridge for futur compatibility

%prep

%setup -q -n %{name}-%{version}

rm -rf root/usr/sbin/systemd/
rm -rf root/var/service/

%build
perl createlinks

%{__mkdir_p} root/etc/openvpn/bridge/ccd
%{__mkdir_p} root/etc/openvpn/bridge/priv
%{__mkdir_p} root/etc/openvpn/bridge/pub
%{__mkdir_p} root/etc/openvpn/bridge/etc
%{__mkdir_p} root/etc/openvpn/bridge/tmp
%{__mkdir_p} root/etc/openvpn/bridge/dev
%{__mkdir_p} root/var/log/openvpn-bridge

%install
/bin/rm -rf $RPM_BUILD_ROOT
(cd root   ; /usr/bin/find . -depth -print | /bin/cpio -dump $RPM_BUILD_ROOT)
# Separate the PHPKI module into its own package build root
mkdir -p ${RPM_BUILD_ROOT}phpki/usr/share/perl5/vendor_perl/esmith/PHPKI
/bin/rm -f %{name}-%{version}-filelist
/sbin/e-smith/genfilelist $RPM_BUILD_ROOT \
  --dir /var/log/openvpn-bridge 'attr(0750,root,root)' \
  --dir /etc/openvpn/bridge/pub 'attr(0755,root,root)' \
  --dir /etc/openvpn/bridge/priv 'attr(0750,root,root)' \
  --dir /etc/openvpn/bridge/ccd 'attr(0755,root,root)' \
  --dir /etc/openvpn/bridge/etc 'attr(0755,root,root)' \
  --dir /etc/openvpn/bridge/tmp 'attr(0770,root,nobody)' \
  --file /usr/bin/ovpn-bridge-update-crl  'attr(0750,root,root)' \
  | sed '\|perl5/vendor_perl/esmith/PHPKI|Id' \
  > %{name}-%{version}-filelist

%files -f %{name}-%{version}-filelist
%defattr(-,root,root)

%files -n perl-esmith-PHPKI-OpenVPN
%defattr(-,root,root)
/usr/share/perl5/vendor_perl/esmith/PHPKI/OpenVPN.pm

%clean 
rm -rf $RPM_BUILD_ROOT
rm -rf ${RPM_BUILD_ROOT}phpki

%post
if [ \! -c /etc/openvpn/bridge/dev/urandom ]; then
    mknod -m 0444 /etc/openvpn/bridge/dev/urandom c 1 9
fi

%preun
