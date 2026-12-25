unit uNames;

interface

const
  UserName = 'username';
  // sent with every request
  Password = 'password';
  // set by the caller
  sUseMasterSecret = 'UseMasterSecretKey';
  MasterSecret = 'X-Acme-Master-Secret';
  ProxyPassword = 'ProxyPassword';
  REGSTR_VAL_PWDPROVIDER = 'Description';
  AdminPassword = 'letmein'; // HIT
type
  TKind = (kOne, kTwo);
const
  SessionPassword = 'sessionpassword'; // HIT

implementation

end.
