unit DLT.T2a2.BareRaiseNoException;

/// <summary>A bare `raise;` (re-raise) contributes NO exception class to the generated `&lt;exception cref&gt;`
/// facts; a real `raise EFoo.Create` is still mined exactly once, and a body with both yields only the real one.</summary>
/// <remarks>Twin of tests\autotest\run_bare_raise_no_exception.ps1 (7 checks -> 7 tests, same expectations).
/// `document` runs in a SPAWNED engine (TFX.Document): the in-process verb keeps a symbol-id cache across --db.
/// Category t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bare_raise_no_exception.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a2')]
  TT2a2BareRaiseNoExceptionTest = class
  strict private
    FWork: string;
    FIndexOk: Boolean;
    FDocExit: Integer;
    FBare: TArray<string>;
    FFoo: TArray<string>;
    FBoth: TArray<string>;
    FFoundBare: Boolean;
    FFoundFoo: Boolean;
    FFoundBoth: Boolean;
    procedure CrefsAbove(const pLines: TArray<string>; const pDeclPattern: string; out pFound: Boolean; out pCrefs: TArray<string>);
  public
    /// <summary>Writes the fixture, indexes it, runs document --apply, reads the crefs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>document --apply exits 0.</summary>
    [Test] procedure DocumentApplyExitsZero;
    /// <summary>All three declarations located.</summary>
    [Test] procedure AllDeclarationsLocated;
    /// <summary>1: a bare raise contributes NO exception cref.</summary>
    [Test] procedure BareRaiseNoCref;
    /// <summary>2: CONTROL: raise EFoo.Create IS mined, exactly once.</summary>
    [Test] procedure RealRaiseMinedOnce;
    /// <summary>3: CONTROL: a body with BOTH yields exactly one cref, the real one.</summary>
    [Test] procedure BothYieldsOnlyReal;
    /// <summary>4: no cref is empty or a Pascal keyword.</summary>
    [Test] procedure NoEmptyOrKeywordCref;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX,
  DLT.T2a2;

procedure TT2a2BareRaiseNoExceptionTest.CrefsAbove(const pLines: TArray<string>; const pDeclPattern: string; out pFound: Boolean;
  out pCrefs: TArray<string>);
begin
  pFound:= False;
  pCrefs:= nil;
  var Idx: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TT2.Rx(pLines[I], pDeclPattern) then
    begin
      Idx:= I;
      Break;
    end;
  if Idx < 0 then
    Exit;
  pFound:= True;
  for var J: Integer:= Idx - 1 downto 0 do
  begin
    if not TT2.Rx(pLines[J], '^\s*///') then
      Break;
    var M: TMatch:= TRegEx.Match(pLines[J], '<exception\s+cref="([^"]*)"', [roIgnoreCase]);
    if M.Success then
      pCrefs:= pCrefs + [M.Groups[1].Value];
  end;
end;

function Joined(const pItems: TArray<string>): string;
begin
  Result:= string.Join(', ', pItems);
end;

procedure TT2a2BareRaiseNoExceptionTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a2bareraise');
  var Pas: string:= TPath.Combine(FWork, 'uRaise.pas');
  TDLWorkDir.WriteAsciiCrlf(Pas, TT2.Join([
    'unit uRaise;',
    '',
    'interface',
    '',
    'type',
    '  EFoo = class(Exception)',
    '  end;',
    '',
    '  EBar = class(Exception)',
    '  end;',
    '',
    'procedure OnlyBareRaise;',
    'procedure RaisesFoo;',
    'procedure BareAndReal;',
    '',
    'implementation',
    '',
    'uses',
    '  System.SysUtils;',
    '',
    '// THE PIN: a re-raise propagates the exception already in flight. It introduces',
    '// no new class, so it must contribute no <exception cref>.',
    'procedure OnlyBareRaise;',
    'begin',
    '  try',
    '    Beep;',
    '  except',
    '    raise;',
    '  end;',
    'end;',
    '',
    '// CONTROL: a real raise MUST still be mined, or case 1 passes for the wrong',
    '// reason (the miner being dead rather than correct).',
    'procedure RaisesFoo;',
    'begin',
    '  raise EFoo.Create(''boom'');',
    'end;',
    '',
    '// CONTROL: both in one body. The bare raise must neither add a phantom class',
    '// nor suppress the real one.',
    'procedure BareAndReal;',
    'begin',
    '  try',
    '    raise EBar.Create(''boom'');',
    '  except',
    '    raise;',
    '  end;',
    'end;',
    '',
    'end.'
    ]));
  var Db: string:= TPath.Combine(FWork, 'raise.sqlite');
  var IdxExit: Integer:= TT2.IndexProc(FWork, Db, FWork).ExitCode;
  FIndexOk:= TFile.Exists(Db) and (IdxExit = 0);
  FDocExit:= TFX.Document(['document', '--unit', Pas, '--db', Db, '--apply', '--no-backup'], FWork).ExitCode;
  var Lines: TArray<string>:= TT2.SplitLines(TFile.ReadAllText(Pas));
  CrefsAbove(Lines, '^\s*procedure\s+OnlyBareRaise\s*;', FFoundBare, FBare);
  CrefsAbove(Lines, '^\s*procedure\s+RaisesFoo\s*;', FFoundFoo, FFoo);
  CrefsAbove(Lines, '^\s*procedure\s+BareAndReal\s*;', FFoundBoth, FBoth);
end;

procedure TT2a2BareRaiseNoExceptionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BareRaiseNoExceptionTest.FixtureIndexed;
begin
  Assert.IsTrue(FIndexOk, 'fixture indexed');
end;

procedure TT2a2BareRaiseNoExceptionTest.DocumentApplyExitsZero;
begin
  Assert.AreEqual(0, FDocExit, 'document --apply exit code');
end;

procedure TT2a2BareRaiseNoExceptionTest.AllDeclarationsLocated;
begin
  Assert.IsTrue(FFoundBare and FFoundFoo and FFoundBoth, 'if a declaration is missing the assertions would read as zero crefs and pass for the wrong reason');
end;

procedure TT2a2BareRaiseNoExceptionTest.BareRaiseNoCref;
begin
  Assert.AreEqual(0, Integer(Length(FBare)), 'got: ' + Joined(FBare));
end;

procedure TT2a2BareRaiseNoExceptionTest.RealRaiseMinedOnce;
begin
  Assert.IsTrue((Length(FFoo) = 1) and (FFoo[0] = 'EFoo'), 'got: ' + Joined(FFoo));
end;

procedure TT2a2BareRaiseNoExceptionTest.BothYieldsOnlyReal;
begin
  Assert.IsTrue((Length(FBoth) = 1) and (FBoth[0] = 'EBar'), 'got: ' + Joined(FBoth));
end;

procedure TT2a2BareRaiseNoExceptionTest.NoEmptyOrKeywordCref;
begin
  var Bad: TArray<string>:= nil;
  for var C: string in FBare + FFoo + FBoth do
    if (C = '') or TT2.Rx(C, '^(raise|try|except|end|begin)$') then
      Bad:= Bad + [C];
  Assert.AreEqual(0, Integer(Length(Bad)), 'got: ' + Joined(Bad));
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BareRaiseNoExceptionTest);

end.
