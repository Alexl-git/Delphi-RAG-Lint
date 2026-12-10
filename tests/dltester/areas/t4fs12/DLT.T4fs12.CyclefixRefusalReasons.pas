unit DLT.T4fs12.CyclefixRefusalReasons;

/// <summary>Twin of run_cyclefix_refusal_reasons.ps1 (lane CYC3, fabcyc cases 14 / 15): a base-class refusal that stays a refusal says WHY in one clause. Four two-unit programs (a `var` parameter, a function result, a function result of a TInterfacedObject descendant, a generic argument) are indexed with a scratch copy of the platform library (class ancestry); per program the refusal KIND and `Fix it: not available` are asserted first, then the clause of that refusal line.</summary>
/// <remarks>Twin of run_cyclefix_refusal_reasons.ps1. 8 checks as the runner, same order, same arms and conditions; the runner's SKIP (exit 0 without the platform library) is the twin's Assert.Pass SKIP. The library is ONE scratch copy of the runner's -LibraryDb default (library-Win32-D13.sqlite, TT4fDb.ScratchCopy; the real file is never given to an engine). Every engine call is a spawned engine in a TC4Fx scratch folder. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_refusal_reasons.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12CyclefixRefusalReasonsTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixRefusalReasonsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LibrarySource = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@19ec -- REVIEWED 2026-12-09 DTEST4F: the runner's own path default; only existence-tested or copied, never opened by an engine
  Lab = 'docs\examples\cycle-lab';
  GenericArgDir = 'tests\fixtures\cyclefix\genericarg';
  TagVar = 'var';
  TagRes = 'res';
  TagRc = 'rc';
  TagGen = 'gen';
  KindCtor = 'ctor-inversion-surface';
  KindBase = 'base-class';
  TailKind = ' and Fix it is not available (unchanged)';
  TailReason = '.reason the refusal says why';
  TimeoutMs = 600000;

type
  TCase = record
    Tag, From, U1, U2, Cls, Kind, Clause: string;
  end;

function NewPair(pFx: TC4Fx; const pDproj, pLib: string; const pC: TCase): string;
begin
  var Root: string:= pFx.P(pC.Tag);
  TDirectory.CreateDirectory(Root);
  for var U: string in [pC.U1, pC.U2] do
    TFile.Copy(TPath.Combine(pC.From, U + '.pas'), TPath.Combine(Root, U + '.pas'), True);
  var Name: string:= 'Reason' + pC.Tag;
  var Dpr: string:= 'program ' + Name + ';'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'uses'#13#10'  ' + pC.U1 + ' in ''' + pC.U1 +
    '.pas'','#13#10'  ' + pC.U2 + ' in ''' + pC.U2 + '.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10;
  TFile.WriteAllText(TPath.Combine(Root, Name + '.dpr'), Dpr, TEncoding.ASCII);
  var Dp: string:= pDproj.Replace('GenericArg', Name).Replace('GenHost.pas', pC.U1 + '.pas').Replace('GenWidget.pas', pC.U2 + '.pas')
    .Replace('DEBUG;$(DCC_Define)', 'DEBUG;LAB_EXTRA;$(DCC_Define)');
  var Proj: string:= TPath.Combine(Root, Name + '.dproj');
  TFile.WriteAllText(Proj, Dp, TEncoding.ASCII);
  var Db: string:= TT4fDb.Guard(Root + '.sqlite');
  TT3.Go(pFx, ['index', '--project', Proj, '--db', Db, '--library-db', pLib], False, TimeoutMs);
  Result:= TT3.Go(pFx, ['cycles', '--plan', '--project', Proj, '--db', Db, '--library-db', pLib], False, TimeoutMs).StdOut;
end;

procedure Refusal(const pPlan, pClass: string; out pKind, pText: string);
begin
  var M: TMatch:= TRegEx.Match(pPlan, '(?m)^- `' + TRegEx.Escape(pClass) + '` \(class, [^)]*\): refused: ([\w-]+) -- (.*)$');
  if M.Success then
  begin
    pKind:= M.Groups[1].Value;
    pText:= M.Groups[2].Value.TrimRight;
  end
  else
  begin
    pKind:= '';
    pText:= '';
  end;
end;

function Cases: TArray<TCase>;
begin
  var LabDir: string:= TDLPaths.Repo(Lab);
  SetLength(Result, 4);  // dl:ok magic-literal@022c -- REVIEWED 2026-12-09 DTEST4F: fixture literal copied from the runner check
  Result[0]:= Default(TCase);
  Result[0].Tag:= TagVar;
  Result[0].From:= LabDir;
  Result[0].U1:= 'LabVarHost';
  Result[0].U2:= 'LabVarWidget';
  Result[0].Cls:= 'TLabVarWidget';
  Result[0].Kind:= KindCtor;
  Result[0].Clause:= 'a base class cannot stand in for it -- the compiler requires the actual and the formal `var` parameter to be of the identical type (E2033), so every caller''s variable would have to be retyped';
  Result[1].Tag:= TagRes;
  Result[1].From:= LabDir;
  Result[1].U1:= 'LabGuardA';
  Result[1].U2:= 'LabGuardB';
  Result[1].Cls:= 'TLabGuardB';
  Result[1].Kind:= KindCtor;
  Result[1].Clause:= 'a function result of type `TLabGuardB` -- every caller''s expression would change type; that is retyping the callers, not a cut';
  Result[2].Tag:= TagRc;
  Result[2].From:= LabDir;
  Result[2].U1:= 'LabRcHost';
  Result[2].U2:= 'LabRcWidget';
  Result[2].Cls:= 'TLabRcWidget';
  Result[2].Kind:= KindCtor;
  Result[2].Clause:= 'not a cut; also, `TLabRcWidget` descends from `TInterfacedObject`: an interface reference would count the object and free it when the reference goes out of scope while plain object references still hold it';
  Result[3].Tag:= TagGen;
  Result[3].From:= TDLPaths.Repo(GenericArgDir);
  Result[3].U1:= 'GenHost';
  Result[3].U2:= 'GenWidget';
  Result[3].Cls:= 'TGenWidget';
  Result[3].Kind:= KindBase;
  Result[3].Clause:= '`TGenWidget` is a generic type argument here (`TList<TGenWidget>`) -- `TList<TGenWidget>` and `TList<TGenWidgetBase>` are different types (E2010)';
end;

function KindId(const pC: TCase): string;
begin
  Result:= pC.Tag + '.kind refusal kind is ' + pC.Kind + TailKind;
end;

procedure TDLT4fs12CyclefixRefusalReasonsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-refusalreasons');
  try
    TDirectory.CreateDirectory(Fx.P('lib'));
    var Lib: string:= TT4fDb.ScratchCopy(LibrarySource, Fx.P('lib'));
    FSkip:= Lib = '';
    if FSkip then
      Exit;
    var Dproj: string:= TFile.ReadAllText(TPath.Combine(TDLPaths.Repo(GenericArgDir), 'GenericArg.dproj'), TEncoding.ASCII);
    for var C: TCase in Cases do
    begin
      var Plan: string:= NewPair(Fx, Dproj, Lib, C);
      var Kind, Text: string;
      Refusal(Plan, C.Cls, Kind, Text);
      FRec.Add(KindId(C), (Kind = C.Kind) and TRegEx.IsMatch(Plan, '(?mi)^Fix it: not available'), 'kind=[' + Kind + '] text=[' + Text + ']');
      FRec.Add(C.Tag + TailReason, Text.Contains(C.Clause), 'text=[' + Text + ']');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12CyclefixRefusalReasonsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12CyclefixRefusalReasonsTest.T1CyclefixRefusalReasonsCheck(const pId: string);
begin
  if FSkip then
    Assert.Pass('SKIP: no platform library (' + LibrarySource + ')');
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= [TagVar + '.kind refusal kind is ' + KindCtor + TailKind, TagVar + TailReason,
    TagRes + '.kind refusal kind is ' + KindCtor + TailKind, TagRes + TailReason,
    TagRc + '.kind refusal kind is ' + KindCtor + TailKind, TagRc + TailReason,
    TagGen + '.kind refusal kind is ' + KindBase + TailKind, TagGen + TailReason];
end;
initialization
  TC4Registry.Add('T1CyclefixRefusalReasonsCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12CyclefixRefusalReasonsTest);

end.
