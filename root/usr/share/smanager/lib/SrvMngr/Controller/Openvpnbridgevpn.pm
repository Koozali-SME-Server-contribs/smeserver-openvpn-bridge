package SrvMngr::Controller::Openvpnbridgevpn;

#----------------------------------------------------------------------
# heading     : Current User
# description : VPN Client Profiles (OpenVPN bridge)
# navigation  : 6000 6500
# menu        : U
#
# routes : start
# name : openvpnbridgevpn,  method : get,  url : /openvpnbridgevpn,          ctlact : openvpnbridgevpn#main
# name : openvpnbridgevpnc, method : get,  url : /openvpnbridgeuser/config,   ctlact : openvpnbridgevpn#do_config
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

# Optional PHPKI integration
my $phpki_available = 0;
my $phpki;
BEGIN {
    eval {
        require esmith::PHPKI::OpenVPN;
        $phpki_available = 1;
    };
}

my $cdb;
my $rdb;

our $pubdir  = '/etc/openvpn/bridge/pub';
our $privdir = '/etc/openvpn/bridge/priv';

sub main {
    my $c = shift;
    $c->app->log->info($c->log_req);
    
    $cdb = esmith::ConfigDB::UTF8->open() || die "Couldn't open config DB\n";
    $rdb = esmith::ConfigDB::UTF8->open('openvpn-bridge')
        || esmith::ConfigDB::UTF8->create('openvpn-bridge');
    
    my %udatas = ();
    $udatas{'trt'} = 'LST';
    $udatas{'user'} = $c->session->{username};
    $udatas{'clients'} = get_user_clients($c->session->{username});
    $udatas{'phpki_available'} = $phpki_available;
    
    $c->stash(title => $c->l('ovp_USER_PANEL_TITLE'), udatas => \%udatas);
    $c->render(template => 'openvpnbridgeuser');
} ## end sub main

sub do_config {
    my $c = shift;
    $c->app->log->info($c->log_req);
    
    $cdb = esmith::ConfigDB::UTF8->open() || die "Couldn't open config DB\n";
    $rdb = esmith::ConfigDB::UTF8->open('openvpn-bridge')
        || esmith::ConfigDB::UTF8->create('openvpn-bridge');
    
    my $common_name = $c->param('common_name') || '';
    
    my %udatas = ();
    $udatas{'trt'} = 'UCNF';
    $udatas{'user'} = $c->session->{username};
    $udatas{'common_name'} = $common_name;
    $udatas{'user_conf'} = get_user_client_conf($common_name);
    $udatas{'phpki_available'} = $phpki_available;
    
    $c->stash(title => $c->l('ovp_USER_PANEL_TITLE'), udatas => \%udatas);
    $c->render(template => 'openvpnbridgeuser');
} ## end sub do_config

#    return a localized string with literal newlines turned into <br>
sub ovp_txt {
    my ($c, $txt) = @_;
    $txt //= '';
    $txt =~ s/\\n/<br>/g;
    $txt =~ s/\n/<br>/g;
    return Mojo::ByteStream->new($txt);
} ## end sub ovp_txt

#    return clients associated with a specific user
sub get_user_clients {
    my ($user) = @_;
    my @clients;
    my @rules = $rdb->get_all_by_prop(type => 'rule');
    for my $rule (@rules) {
        my $rule_user = $rule->prop('user') || 'admin';
        if ($rule_user eq $user) {
            push @clients, {
                cn      => $rule->key,
                comment => $rule->prop('comment') || '',
                ip      => $rule->prop('ip') || '',
                tlsMode => $rule->prop('tlsMode') || 'tls-auth',
                phpkiCert => $rule->prop('phpkiCert') || '',
            };
        }
    }
    return \@clients;
} ## end sub get_user_clients

#    return the current TLS mode (tls-auth or tls-crypt)
sub get_current_tls_mode {
    my $mode = $cdb->get_prop('openvpn-bridge', 'tlsMode') || 'tls-auth';
    return $mode eq 'tls-crypt' ? 'tls-crypt' : 'tls-auth';
} ## end sub get_current_tls_mode

#    return a client configuration file for a specific user/rule
sub get_user_client_conf {
    my ($common_name) = @_;
    my $rec = $rdb->get($common_name);
    return "Rule not found: $common_name\n" unless $rec;
    
    my $tls_mode = $rec->prop('tlsMode') || get_current_tls_mode();
    my $phpki_cert = $rec->prop('phpkiCert') || '';
    
    # If phpki is available and a cert is associated, use phpki to generate config
    if ($phpki_available && $phpki_cert) {
        $phpki = esmith::PHPKI::OpenVPN->new();
        my $conf = $phpki->get_client_config(user => $phpki_cert, tls_mode => $tls_mode);
        return $conf if $conf;
    }
    
    # Fallback to reading from bridge files
    return get_fallback_conf($tls_mode);
} ## end sub get_user_client_conf

#    Fallback configuration from bridge pub/priv files
sub get_fallback_conf {
    my ($tls_mode) = @_;
    my $fic = '';
    $fic .= "client\n";
    $fic .= "dev tap\n";
    $fic .= "proto udp\n";
    $fic .= "remote " . $cdb->get('SystemName')->value . "." . $cdb->get('DomainName')->value . "\n";
    $fic .= "tls-client\n";
    if ($tls_mode eq 'tls-crypt') {
        $fic .= "tls-crypt takey.pem\n" if (-e "$privdir/takey.pem" && !-z "$privdir/takey.pem");
    } else {
        $fic .= "tls-auth takey.pem 1\n" if (-e "$privdir/takey.pem" && !-z "$privdir/takey.pem");
    }
    $fic .= "remote-cert-tls server\n\n";
    $fic .= "<ca>\n";
    $fic .= read_pem('cacert.pem') . "\n";
    $fic .= "</ca>\n";
    if (-e "$privdir/takey.pem" && !-z "$privdir/takey.pem") {
        $fic .= "\n";
        if ($tls_mode eq 'tls-crypt') {
            $fic .= "<tls-crypt>\n";
            $fic .= read_pem('takey.pem') . "\n";
            $fic .= "</tls-crypt>\n";
        } else {
            $fic .= "<tls-auth>\n";
            $fic .= read_pem('takey.pem') . "\n";
            $fic .= "</tls-auth>\n";
        }
    }
    return $fic;
} ## end sub get_fallback_conf

#    return the content of a pem file
sub read_pem {
    my ($pem) = @_;
    my $dir = '';
    if (($pem eq 'cacert.pem') || ($pem eq 'cert.pem') || ($pem eq 'dh.pem')) {
        $dir = $pubdir;
    } else {
        $dir = $privdir;
    }
    my $ret = '';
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

1;
