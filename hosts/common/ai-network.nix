{
  # Reserve these existing DHCP leases on the router before deployment.
  hermaeus = "192.168.1.183";
  magnus = "192.168.1.107";
  magnusInterface = "enp6s0";
  hermaeusInterface = "enp1s0";
  domain = "ai.ltvnt.com";
  magnusProxyPort = 11435;
  terminalHost = "10.77.0.1";
  terminal = "10.77.0.2";
}
