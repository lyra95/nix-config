let
  identities = import ../../identities.nix;
in {
  "tailscale_authkey.age".publicKeys = with identities; [nas-root];
}
