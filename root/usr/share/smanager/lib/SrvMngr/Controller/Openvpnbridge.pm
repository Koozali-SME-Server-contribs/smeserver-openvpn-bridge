package SrvMngr::Controller::Openvpnbridge;

#----------------------------------------------------------------------
# heading       : VPN
# description   : OpenVPN bridge
# navigation    : 6500 200
#
# name : openvpnbridge,  method : get,  url : /openvpnbridge,  ctlact : openvpnbridge#main
# name : openvpnbridged, method : post, url : /openvpnbridge,  ctlact : openvpnbridge#do_display
# name : openvpnbridger, method : get,  url : /openvpnbridge/config, ctlact : openvpnbridge#do_display
# name : openvpnbridgeu, method : post, url : /openvpnbridge/config, ctlact : openvpnbridge#do_action
#
# routes : end
#----------------------------------------------------------------------
use strict;
use warnings;
use Mojo::Base 'Mojolicious::Controller';
use Mojo::ByteStream;
use Locale::gettext;
use SrvMngr::I18N;
use SrvMngr qw(theme_list init_session);
use esmith::ConfigDB::UTF8;
use esmith::util;
use Net::OpenVPN::Manage;
use Net::IP;
use esmith::PHPKI::OpenVPN;

my $phpki = esmith::PHPKI::OpenVPN->new();
my $phpki_available = $phpki->is_phpki_available();

my $cdb;
my $rdb;

our $pubdir  = '/etc/openvpn/bridge/pub';
our $privdir = '/etc/openvpn/bridge/priv';

sub main {
    my $c         = shift;
    $c->app->log->info($c->log_req);
    $phpki = esmith::PHPKI::OpenVPN->new();
    $phpki_available = $phpki->is_phpki_available();
    my %ovp_datas = ();
    $cdb = esmith::ConfigDB::UTF8->open() || die "Couldn't open config DB\n";
    $rdb = esmith::ConfigDB::UTF8->open('openvpn-bridge')
        || esmith::ConfigDB::UTF8->create('openvpn-bridge');
    my $title = $c->l('ovp_FORM_TITLE');
    $ovp_datas{'trt'}        = 'LST';
    $ovp_datas{'status'}     = get_status($c);
    $ovp_datas{'link'}       = get_link_status($c);
    $ovp_datas{'auth_type'}  = get_auth_type($c);
    $ovp_datas{'ip_pool'}    = get_ip_pool();
    ($ovp_datas{'crt_status'}, $ovp_datas{'crt_ok'}) = crt_status($c);
    $ovp_datas{'hmac'}       = get_current_hmac();
    $ovp_datas{'cipher'}     = get_current_cipher();
    $ovp_datas{'tls_mode'}   = get_current_tls_mode();
    $ovp_datas{'phpki_available'} = $phpki_available;
    $c->stash(title => $title, ovp_datas => \%ovp_datas);
    $c->render(template => 'openvpnbridge');
} ## end sub main

sub do_display {
    my $c         = shift;
    $c->app->log->info($c->log_req);
    my $trt       = $c->flash('trt') || $c->param('trt') || 'LST';
    $phpki = esmith::PHPKI::OpenVPN->new();
    $phpki_available = $phpki->is_phpki_available();
    return $c->main if $trt eq 'LST';

    my %ovp_datas = ();
    my $title     = $c->l('ovp_FORM_TITLE');
    $cdb = esmith::ConfigDB::UTF8->open() || die "Couldn't open config DB\n";
    $rdb = esmith::ConfigDB::UTF8->open('openvpn-bridge')
        || esmith::ConfigDB::UTF8->create('openvpn-bridge');
    $ovp_datas{'trt'} = $trt;
    $ovp_datas{'phpki_available'} = $phpki_available;

    if ($trt eq 'CFG') {
        $ovp_datas{'status'}     = get_prop('status', 'disabled');
        $ovp_datas{'auth_type'}  = get_prop('userAuth', 'CrtWithPass');
        $ovp_datas{'start_pool'} = get_prop('startPool', '');
        $ovp_datas{'end_pool'}   = get_prop('endPool', '');
        $ovp_datas{'hmac'}       = get_current_hmac();
        $ovp_datas{'cipher'}     = get_current_cipher();
        $ovp_datas{'comp'}       = get_prop('compLzo', 'disabled');
        $ovp_datas{'tls_mode'}   = get_current_tls_mode();
    } ## end if ($trt eq 'CFG')

    if ($trt eq 'NRM') {
        $ovp_datas{'action'}      = $c->param('action') || 'create';
        $ovp_datas{'common_name'} = $c->param('common_name') || '';

        if ($ovp_datas{'action'} eq 'modify' && $ovp_datas{'common_name'}) {
            my $rec = $rdb->get($ovp_datas{'common_name'});

            if ($rec) {
                $ovp_datas{'comment'}      = $rec->prop('comment')      || '';
                $ovp_datas{'reserved_ip'}  = $rec->prop('ip')           || '';
                $ovp_datas{'gw_redirect'}  = $rec->prop('redirectGW')   || 'disabled';
                $ovp_datas{'access'}       = $rec->prop('access')       || 'allowed';
                $ovp_datas{'tls_mode'}     = get_current_tls_mode();
                $ovp_datas{'user'}         = $rec->prop('user')         || 'admin';
                $ovp_datas{'phpki_cert'}   = $rec->prop('phpkiCert')    || '';
            } ## end if ($rec)
        } ## end if ($ovp_datas{'action'}...)
        else {
            $ovp_datas{'tls_mode'} = get_current_tls_mode();
            $ovp_datas{'user'}     = 'admin';
            $ovp_datas{'phpki_cert'} = '';
        }

        # Load available PHPKI client/client-server certs if available
        if ($phpki_available) {
            $phpki = esmith::PHPKI::OpenVPN->new();
            my $certs = $phpki->list_client_certs() || [];
            $ovp_datas{'phpki_certs'} = $certs;
            $ovp_datas{'phpki_users'} = $certs;
        }
        else {
            $ovp_datas{'phpki_certs'} = [];
            $ovp_datas{'phpki_users'} = [];
        }
        # Load SME users
        $ovp_datas{'sme_users'} = get_sme_users();
    } ## end if ($trt eq 'NRM')

    if ($trt eq 'REM') {
        $ovp_datas{'common_name'} = $c->param('common_name') || '';
        my $rec = $rdb->get($ovp_datas{'common_name'});
        $ovp_datas{'comment'} = $rec->prop('comment') || '' if $rec;
    } ## end if ($trt eq 'REM')

    if ($trt eq 'DSC') {
        $ovp_datas{'common_name'} = $c->param('common_name') || '';
    } ## end if ($trt eq 'DSC')

    if ($trt eq 'RUL') {
        my @rules = $rdb->get_all_by_prop(type => 'rule');
        # Enrich rules with user and phpki cert info
        for my $rule (@rules) {
            $rule->{user} = $rule->prop('user') || 'admin';
            $rule->{tlsMode} = get_current_tls_mode();
            $rule->{phpkiCert} = $rule->prop('phpkiCert') || '';
            $rule->{hasPhpkiCert} = 0;
            if ($phpki_available && $rule->{phpkiCert}) {
                $phpki = esmith::PHPKI::OpenVPN->new();
                $rule->{hasPhpkiCert} = $phpki->has_user_cert($rule->{phpkiCert}) ? 1 : 0;
            }
        }
        $c->stash(rules => \@rules);
    } ## end if ($trt eq 'RUL')

    if ($trt eq 'CLT') {
        $ovp_datas{'clients'} = get_clients($c);
    } ## end if ($trt eq 'CLT')

    if ($trt eq 'CRT') {
        my $phpki = esmith::PHPKI::OpenVPN->new();
        $ovp_datas{'phpki_avail'} = $phpki->is_phpki_available();
        # do not overwrite if do_action prefill them with phpki
        $ovp_datas{'crl_url'} //= get_prop('CrlUrl', '');
        $ovp_datas{'ca_pem'}  //= read_pem($c, 'cacert.pem')  || '';
        $ovp_datas{'crt_pem'} //= read_pem($c, 'cert.pem')    || '';
        $ovp_datas{'key_pem'} //= read_pem($c, 'key.pem')     || '';
        $ovp_datas{'dh_pem'}  //= read_pem($c, 'dh.pem')      || '';
        $ovp_datas{'ta_pem'}  //= read_pem($c, 'takey.pem')   || '';
    } ## end if ($trt eq 'CRT')

    if ($trt eq 'CNF') {
        $ovp_datas{'conf'} = get_client_conf();
    } ## end if ($trt eq 'CNF')

    if ($trt eq 'UCNF') {
        $ovp_datas{'common_name'} = $c->param('common_name') || '';
        $ovp_datas{'user_conf'} = get_user_client_conf($ovp_datas{'common_name'});
    } ## end if ($trt eq 'UCNF')

    $c->stash(title => $title, ovp_datas => \%ovp_datas);
    $c->render(template => 'openvpnbridge');
} ## end sub do_display

#    return a localized string with literal newlines turned into <br>,
#    safe for raw output in templates (lexicon strings are plain text)
sub ovp_txt {
    my ($c, $txt) = @_;
    $txt //= '';
    $txt =~ s/\\n/<br>/g;
    $txt =~ s/\n/<br>/g;
    return Mojo::ByteStream->new($txt);
} ## end sub ovp_txt

sub do_action {
    my $c         = shift;
    $c->app->log->info($c->log_req);
    my $trt       = ($c->param('trt') || '');
    my %ovp_datas = ();
    my $title     = $c->l('ovp_FORM_TITLE');
    $ovp_datas{'trt'} = 'LST';
    my $result = '';
    my $res    = '';
    $cdb = esmith::ConfigDB::UTF8->open() || die "Couldn't open config DB\n";
    $rdb = esmith::ConfigDB::UTF8->open('openvpn-bridge')
        || esmith::ConfigDB::UTF8->create('openvpn-bridge');

    if ($trt eq 'CFG') {
        $res = validate_settings($c);
        $result .= $res unless $res eq 'OK';

        if (!$result) {
            apply_settings($c);
            $result = $c->l('ovp_SUCCESS');
        } ## end if (!$result)
    } ## end if ($trt eq 'CFG')

    if ($trt eq 'NRM') {
        $res = create_or_modify_rule($c);
        $result .= $res unless $res eq 'OK';

        if (!$result) {
            $result = $c->l('ovp_SUCCESS');
            $c->flash( trt => 'RUL' );
        }
    } ## end if ($trt eq 'NRM')

    if ($trt eq 'REM') {
        if ($c->param('cancel')) {
            $c->flash(error => $c->l('ovp_CANCELED'));
            return $c->redirect_to('/openvpnbridge');
        } ## end if ($c->param('cancel'))

        $res = remove_rule($c);
        $result .= $res unless $res eq 'OK';

        if (!$result) {
            $result = $c->l('ovp_SUCCESS');
            $c->flash( trt => 'RUL' );
        }
    } ## end if ($trt eq 'REM')

    if ($trt eq 'DSC') {
        if ($c->param('cancel')) {
            $c->flash(error => $c->l('ovp_CANCELED'));
            return $c->redirect_to('/openvpnbridge');
        } ## end if ($c->param('cancel'))

        $res = disconnect_client($c);
        $result .= $res unless $res eq 'OK';

        if (!$result) {
            $result = $c->l('ovp_CLIENT_DISCONNECTED');
        }
    } ## end if ($trt eq 'DSC')

    if ($trt eq 'CRT') {
        my $import_data;
        if ($c->param('import_phpki')) {
            my $phpki  = esmith::PHPKI::OpenVPN->new();
            my $bundle = $phpki->get_server_bundle(
                cn          => 'openvpn',
                cert_type   => 'vpn_server_ext',
                auto_create => 1,
            );

            if ($bundle) {
                $import_data = {
                    ca_pem  => $bundle->{ca_cert}     || '',
                    crt_pem => $bundle->{server_cert} || '',
                    key_pem => $bundle->{server_key}  || '',
                    dh_pem  => $bundle->{dh_params}   || '',
                    ta_pem  => $bundle->{static_key}  || '',
                    crl_url => $c->param('crl_url') || $bundle->{crl_url},
                };
            }
            else {
                $result .= $c->l('ovp_PHPKI_IMPORT_ERROR');
            }
        }

        if (!$result) {
            $res = write_pem($c, $import_data);
            $result .= $res unless $res eq 'OK';

            if (!$result) {
                $result = $c->l('ovp_SUCCESS');
            }
        }
    }

    if ($res ne 'OK') {
        $c->stash(error => $result);
        return $c->do_display;
    } ## end if ($res ne 'OK')

    my $message = "'Openvpnbridge' update ($trt) DONE";
    $c->app->log->info($message);
    $c->flash(success => $result);
    if ($trt eq 'NRM' || $trt eq 'REM') {
       return $c->redirect_to('/openvpnbridge/config?trt=RUL');
    }
    $c->redirect_to('/openvpnbridge');
} ## end sub do_action

#    return the requested openvpn-bridge configuration property
sub get_prop {
    my ($prop, $default) = @_;
    return $cdb->get_prop('openvpn-bridge', $prop) || $default;
} ## end sub get_prop

#    return the localized service status
sub get_status {
    my ($c) = @_;
    my $status = get_prop('status', 'disabled');
    return $c->l('ENABLED') if $status eq 'enabled';
    return $c->l('DISABLED');
} ## end sub get_status

#    return the localized authentication mode
sub get_auth_type {
    my ($c) = @_;
    my $auth_type = get_prop('userAuth', 'CrtWithPass');
    return $c->l('ovp_CRT_ONLY')      if $auth_type eq 'CrtOnly';
    return $c->l('ovp_CRT_WITH_PASS') if $auth_type eq 'CrtWithPass';
    return $c->l('ovp_BAD_VALUE');
} ## end sub get_auth_type

#    return the clients IP pool as a display string
sub get_ip_pool {
    my $start = get_prop('startPool', '') || "x.x.x.x";
    my $end   = get_prop('endPool', '')   || "x.x.x.x";
    return "$start - $end";
} ## end sub get_ip_pool

#    return the current TLS mode (tls-auth or tls-crypt)
sub get_current_tls_mode {
    my $mode = get_prop('tlsMode', 'tls-auth');
    return $mode eq 'tls-crypt' ? 'tls-crypt' : 'tls-auth';
} ## end sub get_current_tls_mode

#    return the status of the link as a localized string
sub get_link_status {
    my ($c) = @_;
    return $c->l('DISABLED') if get_prop('status', 'disabled') ne 'enabled';

    my $act = `/usr/bin/systemctl is-active openvpn-bridge.service`;
    chomp $act;
    return $c->l('ovp_SYSTEMD_RETURNED') . " $act" unless $act eq "active";

    my $vpn = vpn_connect()
        or return $c->l('ovp_ERROR_CONNECT_TO_MANAGER');
    my $r = $vpn->status_ref();
    return $c->l('ovp_UP')   if $r->{TITLE};
    return $c->l('ovp_ERROR');
} ## end sub get_link_status

#    return a connected Net::OpenVPN::Manage object
sub vpn_connect {
    my $param = get_prop('management', '') or return undef;
    my ($host, $port, $pass) = split(/:/, $param);
    my $vpn = Net::OpenVPN::Manage->new({
        host     => $host,
        port     => $port,
        password => $pass,
        timeout  => 3
    });
    return undef unless $vpn->connect();
    return $vpn;
} ## end sub vpn_connect

#    return an array ref of connected clients
#    each entry is a hash ref with cn, realip, virtip, sent, received, since
#    returns undef if the management interface is unreachable
sub get_clients {
    my ($c)  = @_;
    my $vpn  = vpn_connect() or return undef;
    my $r    = $vpn->status_ref();
    return undef unless ref($r) eq 'HASH';
    my @clients;

    foreach (@{$r->{CLIENT_LIST} || [] }) {
        my $cn = $$_[0];
        my ($realip, $remoteport) = split(/:/, $$_[1]);
        push @clients, {
            cn       => $cn,
            realip   => "$realip ($remoteport)",
            virtip   => $$_[2],
            virtip6  => $$_[3],
            sent     => sprintf("%.2f", $$_[4] / 1048576) . ' MB',
            received => sprintf("%.2f", $$_[5] / 1048576) . ' MB',
            since    => $$_[6],
        };
    } ## end foreach (@{$r->{CLIENT_LIST...}})
    return \@clients;
} ## end sub get_clients

#    return the certificates status as a localized string
#    and a true/false ok flag so the template can pick a css class
sub crt_status {
    my ($c) = @_;

    my $bridge = $cdb->get_prop('bridge', 'status') || 'disabled';
    return ($c->l('ovp_BRIDGE_NOT_ENABLED'), 0) unless $bridge eq 'enabled';

    if (
        ((-z "$pubdir/cacert.pem") || (!-e "$pubdir/cacert.pem")) ||
        ((-z "$pubdir/cert.pem")   || (!-e "$pubdir/cert.pem"))   ||
        ((-z "$privdir/key.pem")   || (!-e "$privdir/key.pem"))   ||
        ((-z "$pubdir/cacrl.pem")  || (!-e "$pubdir/cacrl.pem"))  ||
        ((-z "$pubdir/dh.pem")     || (!-e "$pubdir/dh.pem"))
    ) {
        return ($c->l('ovp_CRT_CONFIG_ERROR'), 0);
    } ## end if (((-z "$pubdir/cacert.pem") || (!-e "$pubdir/cacert.pem")) ||...)
    return ($c->l('ovp_CRT_CONFIG_OK'), 1);
} ## end sub crt_status

#    validate the settings page entries
sub validate_settings {
    my ($c) = @_;
    my $start = $c->param('start_pool') || '';
    my $end   = $c->param('end_pool')   || '';

    my $res = ip_is_in_local_net($c, $start);
    return $res unless $res eq 'OK';
    $res = not_in_dhcp_range($c, $start);
    return $res unless $res eq 'OK';
    $res = ip_is_in_local_net($c, $end);
    return $res unless $res eq 'OK';
    $res = not_in_dhcp_range($c, $end);
    return $res unless $res eq 'OK';
    $res = end_is_after_start($c, $start, $end);
    return $res unless $res eq 'OK';
    return 'OK';
} ## end sub validate_settings

#    write the settings to the configuration database and raise the update event
sub apply_settings {
    my ($c) = @_;
    $cdb->set_prop('openvpn-bridge', 'status',    $c->param('status'));
    $cdb->set_prop('openvpn-bridge', 'userAuth',  $c->param('auth_type'));
    $cdb->set_prop('openvpn-bridge', 'startPool', $c->param('start_pool'));
    $cdb->set_prop('openvpn-bridge', 'endPool',   $c->param('end_pool'));
    $cdb->set_prop('openvpn-bridge', 'compLzo',   $c->param('Compression'));
    $cdb->set_prop('openvpn-bridge', 'tlsMode',   $c->param('tls_mode'));

    if ($c->param('hmac') eq 'SHA1') {
        my $tmpk = $cdb->get('openvpn-bridge');
        $tmpk->delete_prop('HMAC');
    } ## end if ($c->param('hmac') eq 'SHA1')
    else {
        $cdb->set_prop('openvpn-bridge', 'HMAC', $c->param('hmac'));
    }

    if ($c->param('cipher') eq 'BF-CBC') {
        my $tmpk = $cdb->get('openvpn-bridge');
        $tmpk->delete_prop('Cipher');
    } ## end if ($c->param('cipher') eq 'BF-CBC')
    else {
        $cdb->set_prop('openvpn-bridge', 'Cipher', $c->param('cipher'));
    }

    system("/sbin/e-smith/signal-event", "openvpn-bridge-update");
    return;
} ## end sub apply_settings

#    create or modify a ccd rule and raise the reload event
sub create_or_modify_rule {
    my ($c)               = @_;
    my $rule              = $c->param('common_name');
    my $comment           = $c->param('comment');
    my $ip                = $c->param('reserved_ip');
    my $gw_redirection    = $c->param('gw_redirection');
    my $access            = $c->param('access');
    my $tls_mode          = $c->param('tls_mode') || get_current_tls_mode();
    my $user              = $c->param('user') || 'admin';
    my $phpki_cert        = $c->param('phpki_cert') || '';
    my $action            = $c->param('form_action') || 'create';

    if ($phpki_cert eq '__CREATE__') {
        my $phpki = esmith::PHPKI::OpenVPN->new();
        return $c->l('ovp_PHPKI_NOT_AVAILABLE') unless $phpki->is_phpki_available();

        if (!$phpki->has_user_cert($rule)) {
            my $serial = $phpki->create_cert(
                cn        => $rule,
                cert_type => 'vpn_client_ext',
                passwd    => '',
            );
            return $c->l('ovp_PHPKI_CREATE_ERROR') unless $serial;
        }
        $phpki_cert = $rule;
    }

    if ($action eq 'create') {
        return $c->l('ovp_CN_CONFLICT') if $rdb->get($rule);

        my $msg = validate_common_name($c, $rule);
        return $msg unless $msg eq 'OK';

        $rdb->new_record(
            $rule,
            {
                comment    => $comment,
                ip         => $ip,
                redirectGW => $gw_redirection,
                access     => $access,
                type       => 'rule',
                user       => $user,
                phpkiCert  => $phpki_cert,
            }
        );
    } ## end if ($action eq 'create')
    else {
        my $rec_rule = $rdb->get($rule);
        return $c->l('ovp_ERROR_OCCURED') unless $rec_rule;
        $rec_rule->set_prop('comment',    $comment);
        $rec_rule->set_prop('ip',         $ip);
        $rec_rule->set_prop('redirectGW', $gw_redirection);
        $rec_rule->set_prop('access',     $access);
        $rec_rule->set_prop('user',       $user);
        $rec_rule->set_prop('phpkiCert',  $phpki_cert);
    } ## end else [ if ($action eq 'create') ]

    if (system("/sbin/e-smith/signal-event", "openvpn-bridge-reload-ccd") != 0) {
        return $c->l('ovp_ERROR_OCCURED');
    } ## end if (system("/sbin/e-smith/signal-event", "openvpn-bridge-reload-ccd") !=...)
    return 'OK';
} ## end sub create_or_modify_rule

#    remove a ccd rule and raise the reload event
sub remove_rule {
    my ($c) = @_;
    my $rule = $c->param('common_name');
    my $rec  = $rdb->get($rule);
    return $c->l('ovp_ERROR_OCCURED') unless $rec;
    $rec->delete();

    if (system("/sbin/e-smith/signal-event", "openvpn-bridge-reload-ccd") != 0) {
        return $c->l('ovp_ERROR_OCCURED');
    } ## end if (system("/sbin/e-smith/signal-event", "openvpn-bridge-reload-ccd") !=...)
    return 'OK';
} ## end sub remove_rule

#    disconnect a client through the management interface
sub disconnect_client {
    my ($c) = @_;
    my $cn  = $c->param('common_name');
    my $vpn = vpn_connect() or return $c->l('ovp_ERROR_CONNECT_TO_MANAGER');
    return $c->l('ovp_ERROR_CONNECT_TO_MANAGER') unless $vpn->kill($cn);
    return 'OK';
} ## end sub disconnect_client

#    write the pem files posted from the certificates page
#    and raise the update event, returns 'OK' or a localized error
sub write_pem {
    my ($c, $override) = @_;
    $override ||= {};

    my $ca  = exists $override->{ca_pem}  ? $override->{ca_pem}  : ($c->param('ca_pem')  // '');
    my $crt = exists $override->{crt_pem} ? $override->{crt_pem} : ($c->param('crt_pem') // '');
    my $key = exists $override->{key_pem} ? $override->{key_pem} : ($c->param('key_pem') // '');
    my $dh  = exists $override->{dh_pem}  ? $override->{dh_pem}  : ($c->param('dh_pem')  // '');
    my $ta  = exists $override->{ta_pem}  ? $override->{ta_pem}  : ($c->param('ta_pem')  // '');
    my $url = exists $override->{crl_url} ? $override->{crl_url} : ($c->param('crl_url') // '');

    # Normalisation des fins de ligne CRLF -> LF et nettoyage des espaces superflus
    for my $pem ($ca, $crt, $key, $dh, $ta) {
        $pem =~ s/\r\n?/\n/g;       # Convertit CRLF (\r\n) et vieux CR (\r) en LF (\n)
        $pem =~ s/\A\s+|\s+\z//g;   # Supprime les lignes vides avant/après le bloc PEM
        $pem .= "\n" if length $pem; # Garantit un saut de ligne final propre
    }
    unless ($url =~ /^(http:\/\/)|(https:\/\/)/) {
        return $c->l('ovp_NOT_A_VALID_URL', $url);
    } ## end unless ($url =~ /^(http:\/\/)|(https:\/\/)/)

    $cdb->set_prop('openvpn-bridge', 'CrlUrl', $url);

    my ($CA, $CRT, $KEY, $DH, $TA);

    if (!open($CA, '>', "$pubdir/cacert.pem")) {
        return $c->l('ovp_ERROR_OPEN_CA');
    }
    print $CA $ca;
    close $CA;

    if (!open($CRT, '>', "$pubdir/cert.pem")) {
        return $c->l('ovp_ERROR_OPEN_CRT');
    }
    print $CRT $crt;
    close $CRT;

    if (!open($KEY, '>', "$privdir/key.pem")) {
        return $c->l('ovp_ERROR_OPEN_KEY');
    }
    print $KEY $key;
    close $KEY;
    chmod(0600, "$privdir/key.pem");
    esmith::util::chownFile("root", "root", "$privdir/key.pem");

    if (!open($DH, '>', "$pubdir/dh.pem")) {
        return $c->l('ovp_ERROR_OPEN_DH');
    }
    print $DH $dh;
    close $DH;

    if (!open($TA, '>', "$privdir/takey.pem")) {
        return $c->l('ovp_ERROR_OPEN_TA');
    }
    print $TA $ta;
    close $TA;
    chmod(0600, "$privdir/takey.pem");
    esmith::util::chownFile("root", "root", "$privdir/takey.pem");

    #    restrict permissions on sensitive data
    esmith::util::chownFile("root", "root", "$privdir");
    esmith::util::chownFile("root", "root", "$pubdir");
    chmod 0700, "$privdir";
    chmod 0755, "$pubdir";

    if (system("/sbin/e-smith/signal-event", "openvpn-bridge-update") != 0) {
        return $c->l('ovp_ERROR_OCCURED');
    } ## end if (system("/sbin/e-smith/signal-event", "openvpn-bridge-update") != 0)
    return 'OK';
} ## end sub write_pem

#    return the content of a pem file
sub read_pem {
    my ($c, $pem) = @_;
    my $dir = '';
    my $ret = '';

    if (($pem eq 'cacert.pem') || ($pem eq 'cert.pem') || ($pem eq 'dh.pem')) {
        $dir = $pubdir;
    } ## end if (($pem eq 'cacert.pem') || ($pem eq 'cert.pem') ||...)
    elsif (($pem eq 'key.pem') || ($pem eq 'takey.pem')) {
        $dir = $privdir;
    } ## end elsif (($pem eq 'key.pem') || ($pem eq 'takey.pem'))

    my $PEM;
    if (!open($PEM, '<', "$dir/$pem")) {
        return '';
    }

    while (<$PEM>) {
        $ret .= $_;
    }
    close $PEM;
    return $ret;
} ## end sub read_pem

#    return a sample client configuration file
sub get_client_conf {
    my $proto    = get_prop('proto', 'udp');
    $proto       = 'tcp-client' if ($proto eq 'tcp');
    my $port     = ($proto eq 'udp' ? (get_prop('UDPPort', '1194')) : (get_prop('TCPPort', '1194')));
    my $mtutest  = get_prop('mtuTest', 'enabled');
    my $fragment = get_prop('fragment', '');
    my $tunmtu   = get_prop('tunMtu', '');
    my $cipher   = get_prop('Cipher', '');
    my $hmac     = get_prop('HMAC', '');
    my $tls_mode = get_current_tls_mode();

    if ($proto eq 'tcp-client') {
        $mtutest  = 'disabled';
        $fragment = '';
    } ## end if ($proto eq 'tcp-client')
    my $fic = '';

    $fic .= "rport $port\n";
    $fic .= "proto $proto\n";
    $fic .= "dev tap\n";
    $fic .= "nobind\n";
    $fic .= "# Uncomment the following line if your system\n# support passtos (not supported on Windows)\n";
    $fic .= "# passtos\n";
    $fic .= "remote " . $cdb->get('SystemName')->value . "." . $cdb->get('DomainName')->value . "\n\n";
    $fic .= "tls-client\n";
    if ($tls_mode eq 'tls-crypt') {
        $fic .= "tls-crypt takey.pem\n"
            if ((-e "$privdir/takey.pem") && (!-z "$privdir/takey.pem"));
    } else {
        $fic .= "tls-auth takey.pem 1\n"
            if ((-e "$privdir/takey.pem") && (!-z "$privdir/takey.pem"));
    }
    $fic .= "remote-cert-tls server\n\n";
    $fic .= "cipher $cipher\n" if (($cipher ne '') && ($cipher ne 'auto'));
    $fic .= "auth $hmac\n"     if (($hmac ne '')   && ($hmac ne 'auto'));
    $fic .= "\n";
    $fic .= (get_prop('userAuth', 'CrtWithPass') eq 'CrtWithPass' ? "auth-user-pass\n\n" : "\n");
    $fic .= "\n";

    if ($mtutest eq 'enabled') {
        $fic .= "mtu-test\n";
    } ## end if ($mtutest eq 'enabled')
    elsif (($mtutest eq 'disabled')) {

        if ($tunmtu ne '') {
            $fic .= "tun-mtu $tunmtu\n";
        } ## end if ($tunmtu ne '')

        if (($proto eq 'udp') && ($fragment ne '')) {
            $fic .= "fragment $fragment\nmssfix\n";
        } ## end if (($proto eq 'udp') && ($fragment ne ''))
    } ## end elsif (($mtutest eq 'disabled'))
    $fic .= "comp-lzo\n";
    $fic .= "pull\n";
    $fic .= "\n";
    $fic .= "# Uncomment and replace user.p12 \n# with the certificate bundle in PKCS12 format\n";
    $fic .= "#pkcs12 user.p12\n\n";
    $fic .= "# You can replace the pkcs12\n# directive with the old ones\n";
    $fic .= "#ca cacert.pem\n#cert user.pem\n#key user-key.pem\n\n";
    $fic .= "# Alternatively you can paste your cert and private key here:\n";
    $fic .= "# client certificate - uncomment and paste between delimiters \n";
    $fic .= "#<cert>\n";
    $fic .= "#</cert>\n";
    $fic .= "# client private key - uncomment and paste between delimiters\n";
    $fic .= "#<key>\n";
    $fic .= "#</key>\n";
    $fic .= "\n";
    $fic .= "# CA certificate\n";
    $fic .= "<ca>\n";
    $fic .= read_pem(undef, 'cacert.pem') . "\n";
    $fic .= "</ca>\n";

    if ((-e "$privdir/takey.pem") && (!-z "$privdir/takey.pem")) {
        $fic .= "\n# Shared TLS key\n";
        if ($tls_mode eq 'tls-crypt') {
            $fic .= "<tls-crypt>\n";
            $fic .= read_pem(undef, 'takey.pem') . "\n";
            $fic .= "</tls-crypt>\n";
        } else {
            $fic .= "<tls-auth>\n";
            $fic .= read_pem(undef, 'takey.pem') . "\n";
            $fic .= "</tls-auth>\n";
        }
    } ## end if ((-e "$privdir/takey.pem") && (!-z "$privdir/takey.pem"))
    return $fic;
} ## end sub get_client_conf

#    return a client configuration file for a specific user/rule
sub get_user_client_conf {
    my ($common_name) = @_;
    my $rec = $rdb->get($common_name);
    return "Rule not found: $common_name\n" unless $rec;
    
    my $tls_mode = get_current_tls_mode(); 
    my $phpki_cert = $rec->prop('phpkiCert') || '';
    
    # If phpki is available and a cert is associated, use phpki to generate config
    if ($phpki_available && $phpki_cert) {
        $phpki = esmith::PHPKI::OpenVPN->new();
        my $conf = $phpki->get_client_config(user => $phpki_cert, tls_mode => $tls_mode);
        return $conf if $conf;
    }
    
    # Fallback to generic client config
    return get_client_conf();
} ## end sub get_user_client_conf

#    Get list of SME users
sub get_sme_users {
    my @users;
    my $udb = esmith::ConfigDB::UTF8->open('users');
    return ['admin'] unless $udb;
    for my $record ($udb->get_all) {
        my $type = $record->type || '';
        # Include standard users and the special 'admin' user
        next unless $type eq 'user' || $record->key eq 'admin';
        push @users, $record->key;
    }
    # Always include admin as fallback
    push @users, 'admin' unless grep { $_ eq 'admin' } @users;
    return \@users;
} ## end sub get_sme_users

#    validations

#    check the ip is valid and belongs to the local network
sub ip_is_in_local_net {
    my ($c, $ip) = @_;

    unless ($ip && Net::IP->new($ip)) {
        return $c->l('ovp_NOT_A_VALID_IP');
    } ## end unless ($ip && Net::IP->new($ip))

    my $local_ip      = $cdb->get('LocalIP')->value();
    my $local_netmask = $cdb->get('LocalNetmask')->value;
    my ($local_network, $local_broadcast) =
        esmith::util::computeNetworkAndBroadcast($local_ip, $local_netmask);

    my ($ip_network, $ip_broadcast) =
        esmith::util::computeNetworkAndBroadcast($ip, $local_netmask);

    if ($ip_network ne $local_network) {
        return $c->l('ovp_NOT_IN_LOCAL_NET');
    } ## end if ($ip_network ne $local_network)
    return 'OK';
} ## end sub ip_is_in_local_net

#    check the ip is not inside the dhcp range
sub not_in_dhcp_range {
    my ($c, $address) = @_;
    my $status = $cdb->get_prop('dhcpd', 'status') || "disabled";
    return 'OK' unless $status eq "enabled";

    my $start = $cdb->get_prop('dhcpd', 'start');
    my $end   = $cdb->get_prop('dhcpd', 'end');

    if (esmith::util::IPquadToAddr($start)
        <= esmith::util::IPquadToAddr($address)
        &&
        esmith::util::IPquadToAddr($address)
        <= esmith::util::IPquadToAddr($end)
    ) {
        return $c->l('ovp_ADDR_IN_DHCP_RANGE');
    } ## end if (esmith::util::IPquadToAddr($start) <= ...)
    return 'OK';
} ## end sub not_in_dhcp_range

#    return the current HMAC algorithm, SHA256 as suggested default
sub get_current_hmac {
    my $cvpn = $cdb->get('openvpn-bridge') or return "SHA256";
    return "SHA1" unless defined $cvpn->prop('HMAC');
    return $cvpn->prop('HMAC');
} ## end sub get_current_hmac

#    return the current cipher, AES-256-GCM as suggested default
sub get_current_cipher {
    my $cvpn = $cdb->get('openvpn-bridge') or return "AES-256-GCM";
    return "BF-CBC" unless defined $cvpn->prop('Cipher');
    return $cvpn->prop('Cipher');
} ## end sub get_current_cipher

#    check the pool end address is after the start address
sub end_is_after_start {
    my ($c, $start, $end) = @_;
    my $start_ip = Net::IP->new($start);
    my $end_ip   = Net::IP->new($end);

    unless ($end_ip->bincomp('gt', $start_ip)) {
        return $c->l('ovp_START_AFTER_END');
    } ## end unless ($end_ip->bincomp('gt', $start_ip))
    return 'OK';
} ## end sub end_is_after_start

#    check the common name only holds allowed characters
sub validate_common_name {
    my ($c, $common_name) = @_;

    unless ($common_name =~ /^([a-zA-Z0-9][\_\.\-a-zA-Z0-9]*)$/) {
        return $c->l('ovp_INVALID_CHARS', $common_name);
    } ## end unless ($common_name =~ /^([a-zA-Z0-9][\_\.\-a-zA-Z0-9]*)$/)
    return 'OK';
} ## end sub validate_common_name

1;
