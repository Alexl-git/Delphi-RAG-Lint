unit DLT.V210n45.DupLibSig;

/// <summary>Row N45 / Q9: duplicate-global-decl, LIBRARY tier, one project unit. Same rule id, two wordings: the project routine repeats the library signature ("same signature ... deliberate redeclare") or differs ("different signature, hides <unit>.<name>").</summary>
/// <remarks>Fixture library + project written by the test and indexed by the spawned engine, as DLT.T4as1.DuplicateGlobalDeclLibraryTier does. Category v210n45.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Library-tier wording by signature.</summary>
  [TestFixture]
  [Category('v210n45')]
  TDLTV210n45DupLibSigTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the fixture, lints once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DupLibSigCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  IDS: array[0..6] of string = (
    'S1: Frob (same signature as the library) is reported',
    'S2: Frob says "same signature" and "deliberate redeclare"',
    'S3: Gets (different signature) is reported',
    'S4: Gets says "different signature, hides LibUnitA.Gets"',
    'S5: Frob does not claim "different signature"; Gets does not claim "same signature"',
    'S6: both keep the old tail "masks the library one"',
    'S7: CProjOnly (single project global, no library twin, no project duplicate) is not reported');

/// <summary>The message of the duplicate-global-decl finding that starts with pName ('' when none).</summary>
function MsgOf(const pAll: TArray<TTwinFind>; const pName: string): string;
begin
  Result:= '';
  for var F: TTwinFind in pAll do
    if (F.Rule = 'duplicate-global-decl') and F.Msg.StartsWith(pName + ' ') then
      Result:= F.Msg;
end;

/// <summary>Every duplicate-global-decl message (diagnostic detail).</summary>
function DupMsgs(const pAll: TArray<TTwinFind>): TArray<string>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if F.Rule = 'duplicate-global-decl' then
      Result:= Result + [F.Msg];
end;

procedure TDLTV210n45DupLibSigTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v210n45duplib');
  try
    Fx.Put('lib\LibUnitA.pas', TT4.Ln(['unit LibUnitA;', '', 'interface', '', 'const', '  CMaxThings = 10;', '', 'procedure Frob;', 'function Gets(A: Integer): Integer;', '',
      'implementation', '', 'procedure Frob;', 'begin', 'end;', '', 'function Gets(A: Integer): Integer;', 'begin', '  Result := A;', 'end;', '', 'end.']));
    Fx.Put('proj\UsesA.pas', TT4.Ln(['unit UsesA;', '', 'interface', '', 'uses', '  LibUnitA;', '', 'const', '  CMaxThings = 20;', '', 'procedure Frob;', 'procedure Gets;', '',
      'implementation', '', 'procedure Frob;', 'begin', 'end;', '', 'procedure Gets;', 'begin', 'end;', '', 'end.']));
    { No project-level duplicate at all: the library tier must still run. CProjOnly is the negative control (no library twin). }
    Fx.Put('proj\Solo.pas', TT4.Ln(['unit Solo;', '', 'interface', '', 'const', '  CProjOnly = 1;', '', 'implementation', '', 'end.']));
    var LibDb: string:= Fx.P('library-fixture.sqlite');
    var PrjDb: string:= Fx.P('proj.sqlite');
    var Ok: Boolean:= (TT4.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]).ExitCode = 0) and (TT4.Go(Fx, ['index', Fx.P('proj'), '--db', PrjDb]).ExitCode = 0);
    Fx.Cwd:= Fx.P('proj');
    var All: TArray<TTwinFind>:= nil;
    if Ok then
      All:= TT4.Finds(Fx, ['lint-all', '--db', PrjDb, '--db', LibDb, '--quiet']);
    var Frob: string:= MsgOf(All, 'Frob');
    var Gets: string:= MsgOf(All, 'Gets');
    FRec.Add(IDS[0], Frob <> '', 'indexed=' + BoolToStr(Ok, True) + ' findings=' + IntToStr(Length(All)) + ' dups=' + TTwinKit.Join(DupMsgs(All)));
    FRec.Add(IDS[1], Frob.Contains('same signature') and Frob.Contains('deliberate redeclare'), Frob);
    FRec.Add(IDS[2], Gets <> '', 'indexed=' + BoolToStr(Ok, True));
    FRec.Add(IDS[3], Gets.Contains('different signature, hides LibUnitA.Gets'), Gets);
    FRec.Add(IDS[4], (not Frob.Contains('different signature')) and (not Gets.Contains('same signature')), Frob + ' // ' + Gets);
    FRec.Add(IDS[5], Frob.Contains('masks the library one') and Gets.Contains('masks the library one'), Frob + ' // ' + Gets);
    FRec.Add(IDS[6], MsgOf(All, 'CProjOnly') = '', TTwinKit.Join(DupMsgs(All)));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV210n45DupLibSigTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV210n45DupLibSigTest.T1DupLibSigCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DupLibSigCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLTV210n45DupLibSigTest);

end.