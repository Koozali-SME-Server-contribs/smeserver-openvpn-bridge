package esmith::PHPKI::OpenVPN;

use strict;
use warnings;
use parent 'esmith::PHPKI';

our $VERSION = '1.00';

sub new {
    my ( $class, %args ) = @_;
    my $ovpn_pub  = delete $args{pub_dir}  || '/etc/openvpn/bridge/pub';
    my $ovpn_priv = delete $args{priv_dir} || '/etc/openvpn/bridge/priv';

    my $self = $class->SUPER::new(%args);
    $self->{ovpn_pub_dir}  = $ovpn_pub;
    $self->{ovpn_priv_dir} = $ovpn_priv;
    return $self;
}

# Check if phpki is installed and configured
sub is_phpki_available {
    my ($self) = @_;
    return ( -d $self->{store_dir} && -r $self->{ca_cert} ) ? 1 : 0;
}

# Check if a user has a valid certificate in phpki
sub has_user_cert {
    my ( $self, $user ) = @_;
    return 0 unless $self->is_phpki_available();
    my $entry = $self->get_last_valid_user_entry($user);
    return $entry ? 1 : 0;
}

# Get the list of users that have certificates in phpki
sub list_phpki_users {
    my ($self) = @_;
    return unless $self->is_phpki_available();
    my $entries = $self->list_index_entries();
    my %seen;
    my @users;
    for my $e (@$entries) {
        next unless $e->{status} eq 'V';
        next if $e->{cn} eq '';
        next if $seen{ $e->{cn} }++;
        push @users, $e->{cn};
    }
    return \@users;
}

# Generate a complete client configuration file for a user
# Includes CA, tls-auth/tls-crypt key, public cert and private key
sub get_client_config {
    my ( $self, %args ) = @_;
    my $user = $args{user} or die "Missing 'user'\n";
    my $tls_mode = $args{tls_mode} || 'tls-auth';    # 'tls-auth' or 'tls-crypt'

    return undef unless $self->is_phpki_available();
    my $entry = $self->get_last_valid_user_entry($user);
    return undef unless $entry;

    my $cert = $self->_resolve_cert_path($entry);
    my $key  = $self->_resolve_key_path($entry);
    return undef unless $cert && $key;

    my $ca_cert = $self->get_ca_cert();
    my $user_cert = _slurp($cert);
    my $user_key = _slurp($key);
    my $tls_key = _slurp("$self->{priv_dir}/takey.pem");

    my $conf = '';
    $conf .= "client\n";
    $conf .= "dev tap\n";
    $conf .= "proto udp\n";
    $conf .= "remote VPN_SERVER 1194\n";
    $conf .= "tls-client\n";
    $conf .= "remote-cert-tls server\n";
    $conf .= "cipher AES-256-GCM\n";
    $conf .= "auth SHA256\n";
    $conf .= "comp-lzo\n";
    $conf .= "pull\n";
    $conf .= "\n";

    # CA certificate
    $conf .= "<ca>\n";
    $conf .= $ca_cert . "\n" if $ca_cert;
    $conf .= "</ca>\n\n";

    # TLS key
    if ($tls_key) {
        if ( $tls_mode eq 'tls-crypt' ) {
            $conf .= "<tls-crypt>\n";
        }
        else {
            $conf .= "<tls-auth>\n";
        }
        $conf .= $tls_key . "\n";
        $conf .= $tls_mode eq 'tls-crypt' ? "</tls-crypt>\n\n" : "</tls-auth>\n\n";
    }

    # User certificate
    $conf .= "<cert>\n";
    $conf .= $user_cert . "\n" if $user_cert;
    $conf .= "</cert>\n\n";

    # User private key
    $conf .= "<key>\n";
    $conf .= $user_key . "\n" if $user_key;
    $conf .= "</key>\n";

    return $conf;
}

# Export user certificate and key to openvpn bridge directories
sub export_user_to_bridge {
    my ( $self, %args ) = @_;
    my $user = $args{user} or die "Missing 'user'\n";

    return 0 unless $self->is_phpki_available();
    my $entry = $self->get_last_valid_user_entry($user);
    return 0 unless $entry;

    my $cert = $self->_resolve_cert_path($entry);
    my $key  = $self->_resolve_key_path($entry);
    return 0 unless $cert && $key;

    # Copy cert to pub directory
    my $pub_cert = "$self->{ovpn_pub_dir}/$user.pem";
    my $pub_key  = "$self->{ovpn_priv_dir}/$user-key.pem";

    my $old_umask = umask(0077);
    my $rc1 = system( '/bin/cp', $cert, $pub_cert );
    my $rc2 = system( '/bin/cp', $key,  $pub_key );
    umask($old_umask);

    return ( $rc1 == 0 && $rc2 == 0 ) ? 1 : 0;
}

# Remove user certificate and key from openvpn bridge directories
sub remove_user_from_bridge {
    my ( $self, %args ) = @_;
    my $user = $args{user} or die "Missing 'user'\n";

    my $pub_cert = "$self->{ovpn_pub_dir}/$user.pem";
    my $pub_key  = "$self->{ovpn_priv_dir}/$user-key.pem";

    unlink($pub_cert) if -f $pub_cert;
    unlink($pub_key)  if -f $pub_key;
    return 1;
}
### from g
# search for a valid openvpn certificate of type vpn server or server/client
sub get_server_entry {
    my ( $self, $cn ) = @_;
    $cn ||= 'openvpn';
    return undef unless $self->is_phpki_available();

    my $entries = $self->list_index_entries();
    my $match;
    for my $e (@$entries) {
        next unless $e->{status} eq 'V';
        next unless $e->{cn} eq $cn;
        # check if available in metadataof  esmith::PHPKI
        # (ex. $e->{cert_type} =~ /^(vpn_server|vpn_client_server)$/ or without restriciton if missing)
        $match = $e;
    }
    return $match;
}

# create server certificate in openvpn if missing
sub ensure_server_cert {
    my ( $self, %args ) = @_;
    my $cn = $args{cn} || 'openvpn';
    return undef unless $self->is_phpki_available();

    my $entry = $self->get_server_entry($cn);
    return $entry if $entry;

    # from esmith::PHPKI (to adapt depending )
    $self->create_cert(
        cn        => $cn,
        cert_type => $args{cert_type} || 'vpn_server_ext', # or 'vpn_client_server_ext'
        email     => $args{email}     || '',
        days      => $args{days}      || 3650,
        passwd    => '',                               # no passphrase 
    );

    return $self->get_server_entry($cn);
}

sub generate_static_key {
    my ($self) = @_;
    my $tmp_key = "/tmp/openvpn_ta_$$.pem";

    my $old_umask = umask(0077);
    my $rc = system( '/usr/sbin/openvpn', '--genkey', '--secret', $tmp_key );
    umask($old_umask);

    return undef unless $rc == 0 && -r $tmp_key;

    my $pem = _slurp($tmp_key);
    unlink($tmp_key);
    return $pem;
}

sub get_server_bundle {
    my ( $self, %args ) = @_;
    my $cn         = $args{cn} || 'openvpn';
    my $auto_create = $args{auto_create} // 1;

    return undef unless $self->is_phpki_available();

    my $entry = $auto_create
        ? $self->ensure_server_cert( cn => $cn, cert_type => $args{cert_type} )
        : $self->get_server_entry($cn);

    return undef unless $entry;

    my $cert_path = $self->_resolve_cert_path($entry);
    my $key_path  = $self->_resolve_key_path($entry);
    my $dh_path   = $self->{dh_file} || "$self->{store_dir}/private/dhparam2048.pem";

    # Réutilise la takey.pem existante du bridge s'il y en a déjà une, sinon en génère une nouvelle
    my $ta_pem = _slurp("$self->{priv_dir}/takey.pem") || $self->generate_static_key();

    return {
        ca_cert     => $self->get_ca_cert(),
        server_cert => _slurp($cert_path),
        server_key  => _slurp($key_path),
        dh_params   => _slurp($dh_path),
        static_key  => $ta_pem,
        crl_url     => 'http://localhost:940/phpki/index.php?stage=dl_crl_pem',
    };
}

# Retourne la liste triée des CN valides de type vpn_client ou vpn_client_server
sub list_client_certs {
    my ($self) = @_;
    return [] unless $self->is_phpki_available();

    my $entries = $self->list_index_entries();
    my %seen;
    my @certs;

    for my $e (@$entries) {
        next unless ( $e->{status} // '' ) eq 'V';
        my $cn = $e->{cn} // '';
        next unless length $cn;
        next if $cn eq 'openvpn'; # Exclut le certificat serveur par défaut
        next if $seen{$cn};

        # Vérifie le profil client via esmith::PHPKI si la méthode est disponible
        if ( $self->can('verify_cert_for_profile') ) {
            next unless $self->verify_cert_for_profile( $e, 'vpn_client' )
                     || $self->verify_cert_for_profile( $e, 'vpn_client_server' );
        }

        $seen{$cn} = 1;
        push @certs, $cn;
    }

    my @sorted = sort { lc($a) cmp lc($b) } @certs;
    return \@sorted;
}

### private
sub _slurp {
    my ($path) = @_;
    return undef unless defined $path && -r $path;
    open( my $fh, '<', $path ) or return undef;
    local $/;
    my $data = <$fh>;
    close $fh;
    return $data;
}

1;
