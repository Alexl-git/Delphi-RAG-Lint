unit DLT.Area.V169sonar4;

/// <summary>Area manifest "v169sonar4": 1.69 SONAR-4 -- Sonar parity rules SQ-10 (cookie-not-secure, cookie-not-httponly,
/// cors-allow-any-origin, server-header-version), SQ-11 (password-hash-no-salt, rsa-weak-padding, widened rsa-key-too-short
/// and fixed-cipher-iv), SQ-4 (secret-in-config-file) and G-71 (sent-not-handled with lint-all --counterpart-db).</summary>
/// <remarks>New tests, not twins of a PowerShell runner.</remarks>

interface

implementation

uses
  DLT.V169sonar4.Rules,
  DLT.V169sonar4.Project;

end.
