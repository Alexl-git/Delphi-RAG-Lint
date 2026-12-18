unit DLT.Area.V170sonarcrypto;

/// <summary>Area manifest "v170sonarcrypto": 1.70 SONARCRYPTO -- Sonar parity rules weak-hash (S4790, OFF),
/// seeded-csprng (S4347), crypto-key-too-short (S4426 beyond RSA), predictable-cipher-iv (S3329 beyond a constant IV)
/// and web-route-any-method (S3752).</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V170sonarcrypto.Rules;

end.
