unit DLT.T2e2.ExceptionClassNaming;

/// <summary>With an empty exceptions config, raise-bare-exception derives a legal, short, stable exception class name from each literal message (illegal literals dropped, short heads kept, generic heads skipped, format specifiers and apostrophes handled, one name for repeated messages), invents no name for a non-literal raise, and an unconfigured run prints no derived name but still fires.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (16 Checks -> 16 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_exception_class_naming.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fExceptionClassNamingTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>WrongCall -> EWrongCall.</summary>
    [Test] procedure WrongCallName;
    /// <summary>StatsmanCall -> EStatsmanWrongCall.</summary>
    [Test] procedure StatsmanShortHeadKept;
    /// <summary>ControlMode -> EUnknownControlMode.</summary>
    [Test] procedure GenericHeadSkipped;
    /// <summary>FieldNotFound -> EFieldNotFound.</summary>
    [Test] procedure IdentErrorPrefixStripped;
    /// <summary>SidFailed -> EConvertSidToStringSidFailed.</summary>
    [Test] procedure IdentifierNotCut;
    /// <summary>InvoiceNotFound -> EInvoiceNotFound.</summary>
    [Test] procedure FormatSpecifierNeverInName;
    /// <summary>CantIdentify -> EInternalErrorCantIdentifyButton.</summary>
    [Test] procedure ApostropheDeleted;
    /// <summary>Every derived name is a legal ASCII Pascal identifier.</summary>
    [Test] procedure NamesAreLegalIdentifiers;
    /// <summary>No derived name exceeds 40 characters.</summary>
    [Test] procedure NamesAtMost40Chars;
    /// <summary>No derived name carries a bare digit run.</summary>
    [Test] procedure NoFormatSpecifierDigits;
    /// <summary>The same message at 3 sites yields one name.</summary>
    [Test] procedure RepeatedMessageOneName;
    /// <summary>That one name carries no numeric suffix.</summary>
    [Test] procedure RepeatedNameHasNoSuffix;
    /// <summary>NoLiteral still raises a raise-bare-exception finding.</summary>
    [Test] procedure NoLiteralStillFires;
    /// <summary>NoLiteral is not given an invented name.</summary>
    [Test] procedure NoLiteralNotNamed;
    /// <summary>Unconfigured: no derived name appears.</summary>
    [Test] procedure UnconfiguredNoDerivedName;
    /// <summary>Unconfigured: raise-bare-exception still fires.</summary>
    [Test] procedure UnconfiguredStillFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir;

procedure TDLT2fExceptionClassNamingTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('excname');
  TT2e.Put(TPath.Combine(FWork, 'src\uRaises.pas'), '''
    unit uRaises;
    interface
    implementation
    uses System.SysUtils;
    procedure WrongCall;
    begin
      raise Exception.Create('Z1.9: Wrong Call');
    end;
    procedure StatsmanCall;
    begin
      raise Exception.Create('Statsman: Wrong Call');
    end;
    procedure ControlMode;
    begin
      raise Exception.Create('Internal Error: Unknown control mode=');
    end;
    procedure FieldNotFound;
    begin
      raise Exception.Create('TBlueprint4_Model.AssignActiveFieldValue ERROR Field not found.');
    end;
    procedure SidFailed;
    begin
      raise Exception.Create('ConvertSidToStringSid failed:');
    end;
    procedure InvoiceNotFound(Id: Integer);
    begin
      raise Exception.CreateFmt('Invoice %d was not found', [Id]);
    end;
    procedure CantIdentify;
    begin
      raise Exception.Create('Internal error, can''t identify the button');
    end;
    procedure NoLiteral(const M: string);
    begin
      raise Exception.Create(M);
    end;
    procedure RepeatA;
    begin
      raise Exception.Create('This plan is set on the HUB screen');
    end;
    procedure RepeatB;
    begin
      raise Exception.Create('This plan is set on the HUB screen');
    end;
    procedure RepeatC;
    begin
      raise Exception.Create('This plan is set on the HUB screen');
    end;
    end.
    ''');
  var CfgOn: string:= TPath.Combine(FWork, 'on.json');
  var CfgOff: string:= TPath.Combine(FWork, 'off.json');
  TT2e.Put(CfgOn, '{ "exceptions": { } }');
  TT2e.Put(CfgOff, '{ }');
  var Manifest: string:= TPath.Combine(FWork, 'manifest.drag-lint.json');
  TT2e.Put(Manifest, '{' + #10 +
    '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },' + #10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "SecRaise", "db": "raise.sqlite", "include": ["src"] } ] }' + #10 + '}');
  var Db: string:= TPath.Combine(FWork, 'out\raise.sqlite');
  TT2e.Eng(['index', '--all', '--config', Manifest, '--only', 'SecRaise', '--jobs', '1'], FWork);
  Assert.IsTrue(TFile.Exists(Db), 'manifest index did not create ' + Db);
  var OnOut: string:= TT2e.Eng(['lint-all', '--db', Db, '--config', CfgOn, '--quiet'], FWork).Both;
  var OffOut: string:= TT2e.Eng(['lint-all', '--db', Db, '--config', CfgOff, '--quiet'], FWork).Both;
  FO.Rec('WrongCallName', OnOut.Contains('EWrongCall'), 'illegal literal Z1.9 not dropped');
  FO.Rec('StatsmanShortHeadKept', OnOut.Contains('EStatsmanWrongCall'), 'dropping the short head collides with the Z1.9 case');
  FO.Rec('GenericHeadSkipped', OnOut.Contains('EUnknownControlMode'), 'generic head not skipped');
  FO.Rec('IdentErrorPrefixStripped', OnOut.Contains('EFieldNotFound'), 'Ident ERROR prefix not stripped');
  FO.Rec('IdentifierNotCut', OnOut.Contains('EConvertSidToStringSidFailed'), 'identifier cut');
  FO.Rec('FormatSpecifierNeverInName', OnOut.Contains('EInvoiceNotFound'), 'format specifier leaked into the name');
  FO.Rec('ApostropheDeleted', OnOut.Contains('EInternalErrorCantIdentifyButton'), 'splitting on the apostrophe loses the negation');
  var Names: TList<string>:= TList<string>.Create;
  try
    // without the scratch folder: a piece of its random name (E12...) is no class name
    for var M: TMatch in TRegEx.Matches(StringReplace(OnOut, FWork, '', [rfReplaceAll, rfIgnoreCase]), '\bE[A-Za-z][A-Za-z0-9]*\b') do
      if (M.Value <> 'Exception') and not Names.Contains(M.Value) then
        Names.Add(M.Value);
    var Illegal: string:= '';
    var TooLong: string:= '';
    var Digits: string:= '';
    for var N: string in Names do
      begin
        if not TRegEx.IsMatch(N, '^E[A-Za-z][A-Za-z0-9]*$') then
          Illegal:= Illegal + N + ' ';
        if Length(N) > 40 then  // dl:ok large-magic-number@5ed5, magic-literal@5ed5 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
          TooLong:= TooLong + N + ' ';
        if TRegEx.IsMatch(N, '\d{2,}') then
          Digits:= Digits + N + ' ';
      end;
    FO.Rec('NamesAreLegalIdentifiers', Illegal = '', 'illegal: ' + Illegal);
    FO.Rec('NamesAtMost40Chars', TooLong = '', 'over: ' + TooLong);
    FO.Rec('NoFormatSpecifierDigits', Digits = '', 'digits: ' + Digits);
  finally
    Names.Free;
  end;
  var Hub: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(OnOut, 'add (EPlanSetOnHUBScreen\d*) to') do
      if not Hub.Contains(M.Groups[1].Value) then
        Hub.Add(M.Groups[1].Value);
    var HubText: string:= string.Join(', ', Hub.ToArray);
    FO.Rec('RepeatedMessageOneName', Hub.Count = 1, 'got: ' + HubText);
    FO.Rec('RepeatedNameHasNoSuffix', Hub.Contains('EPlanSetOnHUBScreen'), 'got: ' + HubText);
  finally
    Hub.Free;
  end;
  FO.Rec('NoLiteralStillFires', TRegEx.IsMatch(OnOut, 'uRaises\.pas:\d+:.*raise-bare-exception'), 'skipped by the rule instead of the namer');
  FO.Rec('NoLiteralNotNamed', not TRegEx.IsMatch(OnOut, 'ENoLiteral|EM\b'), 'an invented name appears');
  FO.Rec('UnconfiguredNoDerivedName', not TRegEx.IsMatch(OffOut, 'EWrongCall|EStatsmanWrongCall|EUnknownControlMode'), 'an absent exceptions block must leave the message byte-identical');
  FO.Rec('UnconfiguredStillFires', OffOut.Contains('raise-bare-exception'), 'the rule did not fire without config');
end;

procedure TDLT2fExceptionClassNamingTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fExceptionClassNamingTest.WrongCallName;
begin
  FO.Expect('WrongCallName');
end;

procedure TDLT2fExceptionClassNamingTest.StatsmanShortHeadKept;
begin
  FO.Expect('StatsmanShortHeadKept');
end;

procedure TDLT2fExceptionClassNamingTest.GenericHeadSkipped;
begin
  FO.Expect('GenericHeadSkipped');
end;

procedure TDLT2fExceptionClassNamingTest.IdentErrorPrefixStripped;
begin
  FO.Expect('IdentErrorPrefixStripped');
end;

procedure TDLT2fExceptionClassNamingTest.IdentifierNotCut;
begin
  FO.Expect('IdentifierNotCut');
end;

procedure TDLT2fExceptionClassNamingTest.FormatSpecifierNeverInName;
begin
  FO.Expect('FormatSpecifierNeverInName');
end;

procedure TDLT2fExceptionClassNamingTest.ApostropheDeleted;
begin
  FO.Expect('ApostropheDeleted');
end;

procedure TDLT2fExceptionClassNamingTest.NamesAreLegalIdentifiers;
begin
  FO.Expect('NamesAreLegalIdentifiers');
end;

procedure TDLT2fExceptionClassNamingTest.NamesAtMost40Chars;
begin
  FO.Expect('NamesAtMost40Chars');
end;

procedure TDLT2fExceptionClassNamingTest.NoFormatSpecifierDigits;
begin
  FO.Expect('NoFormatSpecifierDigits');
end;

procedure TDLT2fExceptionClassNamingTest.RepeatedMessageOneName;
begin
  FO.Expect('RepeatedMessageOneName');
end;

procedure TDLT2fExceptionClassNamingTest.RepeatedNameHasNoSuffix;
begin
  FO.Expect('RepeatedNameHasNoSuffix');
end;

procedure TDLT2fExceptionClassNamingTest.NoLiteralStillFires;
begin
  FO.Expect('NoLiteralStillFires');
end;

procedure TDLT2fExceptionClassNamingTest.NoLiteralNotNamed;
begin
  FO.Expect('NoLiteralNotNamed');
end;

procedure TDLT2fExceptionClassNamingTest.UnconfiguredNoDerivedName;
begin
  FO.Expect('UnconfiguredNoDerivedName');
end;

procedure TDLT2fExceptionClassNamingTest.UnconfiguredStillFires;
begin
  FO.Expect('UnconfiguredStillFires');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fExceptionClassNamingTest);

end.
