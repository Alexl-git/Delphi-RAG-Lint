unit DLT.V260known26.PasswordScope;

/// <summary>KNOWN26 item 5: OSAuthent excuses an empty password only on the connection that switches it on, not on another
/// connection of the same routine.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>empty-db-password over one routine with one or two connections.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260PasswordScopeTest = class
  public
    /// <summary>B switches OSAuthent on, A has the empty password: 1.</summary>
    [Test] procedure OtherConnection_Values;
    /// <summary>The same with the Params.Password property and OSAuthent in a connection string: 1.</summary>
    [Test] procedure OtherConnection_Property;
    /// <summary>OSAuthent only in a comment excuses nothing: 1.</summary>
    [Test] procedure Comment_IsNoLogin;
    /// <summary>Control: the same connection, either order: 0.</summary>
    [Test] procedure SameConnection;
    /// <summary>Control: the same connection through a typed cast, a local alias, a string list or a with block: 0.</summary>
    /// <param name="pLogin">The statements that set OSAuthent.</param>
    [TestCase('Cast', '  TParams(A.Params).OSAuthent := True;')]
    [TestCase('Alias', '  P := A.Params; P.Values[''OSAuthent''] := ''Yes'';')]
    [TestCase('List', '  L.Add(''OSAuthent=Yes''); A.Params.Assign(L);')]
    [TestCase('With', '  with A.Params do begin Add(''OSAuthent=Yes''); end;')]
    procedure SameConnection_OtherShapes(const pLogin: string);
    /// <summary>Control: two connections, each with its own OSAuthent: 0.</summary>
    [Test] procedure BothTrusted;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.V260known26.Common;

const
  EMPTY_A = '  A.Params.Values[''Password''] := '''';' + CRLF;
  TRUST_A = '  A.Params.Values[''OSAuthent''] := ''Yes'';' + CRLF;
  TRUST_B = '  B.Params.Values[''OSAuthent''] := ''Yes'';' + CRLF;

{ Lints a routine that sets up the two connections A and B and opens A, and compares the number of empty-db-password findings. }
procedure Check(const pBody: string; pFindings: Integer);
begin
  var Dir: string:= TDLWorkDir.New('v260kpw');
  var Path: string:= TPath.Combine(Dir, 'Login.pas');
  WriteSource(Path, UnitText('Login', pBody + '  A.Open;' + CRLF, 'Go(A, B: TFDConnection)'));
  var R: TDLProcResult:= RunEngine(Dir, ['lint', Path, '--rule', 'empty-db-password', '--json']);
  Assert.StartsWith('[', R.StdOut.Trim, R.Both);
  Assert.AreEqual(pFindings, Integer(TRegEx.Matches(R.StdOut, '"rule"\s*:\s*"empty-db-password"').Count), R.Both);
end;

procedure TDLTV260PasswordScopeTest.OtherConnection_Values;
begin
  Check(EMPTY_A + TRUST_B, 1);
end;

procedure TDLTV260PasswordScopeTest.OtherConnection_Property;
begin
  Check('  B.ConnectionString := ''Server=x;OSAuthent=Yes;Database=d'';' + CRLF + '  A.Params.Password := '''';' + CRLF, 1);
end;

procedure TDLTV260PasswordScopeTest.Comment_IsNoLogin;
begin
  Check('  // no OSAuthent = Yes here' + CRLF + EMPTY_A, 1);
end;

procedure TDLTV260PasswordScopeTest.SameConnection;
begin
  Check(EMPTY_A + TRUST_A, 0);
  Check(TRUST_A + EMPTY_A, 0);
end;

procedure TDLTV260PasswordScopeTest.SameConnection_OtherShapes(const pLogin: string);
begin
  Check(EMPTY_A + pLogin + CRLF, 0);
end;

procedure TDLTV260PasswordScopeTest.BothTrusted;
begin
  Check(EMPTY_A + TRUST_B + TRUST_A + '  B.Params.Values[''Password''] := '''';' + CRLF, 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260PasswordScopeTest);

end.