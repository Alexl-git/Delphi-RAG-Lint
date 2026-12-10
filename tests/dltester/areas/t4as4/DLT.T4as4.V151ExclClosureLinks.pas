unit DLT.T4as4.V151ExclClosureLinks;

/// <summary>Twin of run_v151_EXCL_closure_links.ps1: a unit nobody reaches through `uses` is not in the project, but one reached by a dfm class, a by-name class lookup or an explicit qualified use IS, and is reported by unit-not-in-dpr; `index --exclude-under` keeps the closure unit and says so.</summary>
/// <remarks>Same 10 checks as the runner: the fixture folder v151-EXCL\links is copied, one spawned `index --project --exclude-under`, one `sql`, two `lint-all --rule unit-not-in-dpr --json`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_EXCL_closure_links.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V151ExclClosureLinksTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4ClosureLinkCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T4as1.Common;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Matching(const pMsgs: TArray<string>; const pPatterns: array of string): Integer;
begin
  Result:= 0;
  for var M: string in pMsgs do
  begin
    var All: Boolean:= True;
    for var P: string in pPatterns do
      All:= All and Rx(M, P);
    if All then
      Inc(Result);
  end;
end;

procedure TDLT4as4V151ExclClosureLinksTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4exclclosure');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-EXCL\links', '');
    var Dproj: string:= Fx.P('App.dproj');
    var Db: string:= Fx.P('app.sqlite');
    var Ix: TDLProcResult:= TT4.Go(Fx, ['index', '--project', Dproj, '--db', Db, '--exclude-under', Fx.P('ext')]);
    var Rows: TTwinRows:= TT4.Sql(Fx, Db, 'SELECT path FROM files');
    var Kept: Integer:= 0;
    var Paths: string:= '';
    for var R: TArray<string> in Rows.Rows do
    begin
      Paths:= Paths + (if Paths = '' then '' else ', ') + R[0];
      if Rx(R[0], '\\ext\\ExtU\.pas$') then  // dl:ok hardcoded-absolute-path@f7a5 -- REVIEWED 2026-12-07 DTEST4A: JSON text of the fixture manifest holding the scratch folder, not a file-system path used by the twin
        Inc(Kept);
    end;
    var IdxOut: string:= Ix.Both.Replace(#13#10, #10);
    FRec.Add('E1 index exit 0 and ExtU.pas kept in the project index', (Ix.ExitCode = 0) and (Kept = 1), 'exit=' + IntToStr(Ix.ExitCode) + ' files=' + Paths);
    FRec.Add('E2 index notes the closure unit kept under the excluded root', Rx(IdxOut, '(?s)exclude-under.*ExtU\.pas'), '');
    FRec.Add('E3 index reports the unlisted closure units UHelper and ExtU', Rx(IdxOut, 'unit-not-in-dpr.*"UHelper"') and Rx(IdxOut, 'unit-not-in-dpr.*"ExtU"'), '');
    var F: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint-all', '--db', Db, '--project', Dproj, '--rule', 'unit-not-in-dpr']);
    var Msgs: TArray<string>:= nil;
    for var X: TTwinFind in F do
      Msgs:= Msgs + [X.Msg];
    FRec.Add('L1 UPane reported via UFormA.dfm (TPaneBox)', Matching(Msgs, ['"UPane"', 'TPaneBox']) = 1, '');
    var DfmAnchors: Integer:= 0;
    var Where: string:= '';
    for var X: TTwinFind in F do
      if Rx(X.Msg, '"UPane"') then
      begin
        Where:= Where + (if Where = '' then '' else ', ') + X.FileName + ':' + IntToStr(X.Line);
        if Rx(X.FileName, 'UFormA\.dfm$') and (X.Line = 7) then  // dl:ok magic-literal@af01 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
          Inc(DfmAnchors);
      end;
    FRec.Add('L1b the dfm link is anchored on UFormA.dfm line 7', DfmAnchors = 1, Where);
    FRec.Add('L2 UPlugin reported via the by-name class lookup', Matching(Msgs, ['"UPlugin"', 'TPlugin']) = 1, '');
    FRec.Add('L3 UGlob reported via the explicit qualified use', Matching(Msgs, ['"UGlob"', 'GlobalCounter']) = 1, '');
    FRec.Add('N1 UOrphan (no link; named only inside a string literal) not reported', Matching(Msgs, ['UOrphan']) = 0, '');
    FRec.Add('N2 Cfg (local variable of that name) not reported', Matching(Msgs, ['"Cfg"']) = 0, '');
    var Off: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint-all', '--db', Db, '--project', Dproj, '--rule', 'unit-not-in-dpr', '--disable', 'unit-not-in-dpr']);
    var OffN: Integer:= 0;
    for var X: TTwinFind in Off do
      if Rx(X.Msg, 'UPane|UPlugin|UGlob') then
        Inc(OffN);
    FRec.Add('P1 positive control: rule disabled -> no link findings', OffN = 0, 'n=' + IntToStr(Length(Off)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V151ExclClosureLinksTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V151ExclClosureLinksTest.T4ClosureLinkCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4ClosureLinkCheck', ['E1 index exit 0 and ExtU.pas kept in the project index', 'E2 index notes the closure unit kept under the excluded root',
    'E3 index reports the unlisted closure units UHelper and ExtU', 'L1 UPane reported via UFormA.dfm (TPaneBox)', 'L1b the dfm link is anchored on UFormA.dfm line 7',
    'L2 UPlugin reported via the by-name class lookup', 'L3 UGlob reported via the explicit qualified use', 'N1 UOrphan (no link; named only inside a string literal) not reported',
    'N2 Cfg (local variable of that name) not reported', 'P1 positive control: rule disabled -> no link findings']);
  TDUnitX.RegisterTestFixture(TDLT4as4V151ExclClosureLinksTest);

end.
