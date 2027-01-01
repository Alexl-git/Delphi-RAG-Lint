unit DLT.T170ai.CyclefixHardcastMulticlassDcc;

/// <summary>Twin of run_cyclefix_hardcast_multiclass_dcc.ps1 (lane 149 CYB, fabcyc row 12): a member hand-over (R2) edge through several
/// classes the consumer reaches by HARD CASTS (`TX(X).M`, the C7 path) gets one per-class plan per class, as an `is` / `as` operand does:
/// m1 (Port with is/as, Aux only hard-cast), m2 (both only hard-cast), m3 (one class only hard-cast) are planned with the right interfaces,
/// applied behind a real dcc gate, the applied copy builds and prints the same, the consumer names no class of the edge and no cycle is
/// left; n1 (a hard cast with no member after it) still refuses type-cast; pc1 (the applied m2 copy with Aux's Note getter returning '')
/// builds and its stdout DIFFERS.</summary>
/// <remarks>Check for check with the runner (3 x 6 + n1 + pc1a + pc1b = 21 checks). Fixture tests\fixtures\cyclefix\memberwrite plus a class
/// TDemoGageAux, patched per case exactly as the runner does; the library is a scratch COPY of the platform library DB. msbuild through
/// TT4e6.GatedBat, `--fix --apply` through TT4eDcc.GatedRun, the other engine calls through the engine exe. A SKIP of the runner (no
/// rsvars.bat / no platform library DB) passes every test with its SKIP text. Category t170ai.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_hardcast_multiclass_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ai')]
  TDLT170aiCyclefixHardcastMulticlassDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T170aiCyclefixHardcastMulticlassDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e6.Common,
  DLT.T170ai.Common;

type
  /// <summary>New-Case's result.</summary>
  THcProj = record
    Root: string;
    Dproj: string;
    Db: string;
  end;

  /// <summary>The runner's script state.</summary>
  THardcast = class
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FLib: string;
    function NewCase(const pTag, pCase: string): THcProj;
    function Cli(const pArgs: array of string): string;
    function Plan(const pP: THcProj): string;
    function CycleLeft(const pP: THcProj): string;
    function Accepted(const pTag: string; const pIfaces: array of string; const pNoClass, pExpect: string): THcProj;
  public
    /// <summary>Binds the scratch folder, the recorder and the library copy.</summary>
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec; const pLib: string);
    /// <summary>Runs m1 m2 m3 n1 pc1.</summary>
    procedure Run;
  end;

const
  FIXTURE = 'tests\fixtures\cyclefix\memberwrite';
  NAME = 'MemberWrite';
  LF = #10;
  PORT_DECL = '  /// <summary>Stand-in for the gage-port form: a channel feeding a log.</summary>';
  PORT_CTOR = '  FLog := TStringList.Create;' + LF;
  ATTACH_OLD = 'procedure TDemoUIConnect.Attach;' + LF + 'begin' + LF + '  if not (Owner is TDemoGagePort) then' + LF + '    Exit;' + LF
    + '  with Owner as TDemoGagePort do' + LF + '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));' + LF + 'end;';
  ONDATA_OLD = '  if not (Sender is TDemoGagePort) then' + LF + '    Exit;' + LF + '  with Sender as TDemoGagePort do' + LF + '  begin' + LF
    + '    // Log and LastGage bind to the port; InBuf binds to Self.' + LF + '    Log.Add(''data '' + InBuf);' + LF
    + '    Log.Add(Format(''gage now %d'', [LastGage]));' + LF
    + '    LastGage := 0; // <-- a WRITE through the with: an interface of reads cannot carry it' + LF + '  end;';
  ONDATA_CAST = '  if Sender.ClassName <> ''TDemoGagePort'' then' + LF + '    Exit;' + LF
    + '  TDemoGagePort(Sender).Log.Add(''data '' + InBuf);' + LF
    + '  TDemoGagePort(Sender).Log.Add(Format(''gage now %d'', [TDemoGagePort(Sender).LastGage]));' + LF
    + '  TDemoGagePort(Sender).LastGage := 0;';
  AUX_LOOP = '  for I := 0 to Owner.ComponentCount - 1 do' + LF + '  begin' + LF + '    Part := Owner.Components[I];' + LF
    + '    if Part.ClassName = ''TDemoGageAux'' then' + LF + '      TDemoGagePort(Owner).Log.Add(''aux '' + TDemoGageAux(Part).Note);' + LF
    + '  end;' + LF;
  ATTACH_VAR = 'procedure TDemoUIConnect.Attach;' + LF + 'var' + LF + '  I: Integer;' + LF + '  Part: TComponent;' + LF + 'begin' + LF;
  IS_AS_HEAD = '  if not (Owner is TDemoGagePort) then' + LF + '    Exit;' + LF + '  with Owner as TDemoGagePort do' + LF;
  UI_LOG = '    Log.Add(Format(''ui connected (last gage %d)'', [LastGage]));' + LF;
  CAST_HEAD = '  if Owner.ClassName <> ''TDemoGagePort'' then' + LF + '    Exit;' + LF;
  CAST_LOG = '  TDemoGagePort(Owner).Log.Add(Format(''ui connected (last gage %d)'', [TDemoGagePort(Owner).LastGage]));' + LF;
  N1_LOOP = '  for I := 0 to Owner.ComponentCount - 1 do' + LF + '  begin' + LF + '    Part := Owner.Components[I];' + LF
    + '    if TDemoGageAux(Part) <> nil then' + LF + '      (Owner as TDemoGagePort).Log.Add(''part'');' + LF + '  end;' + LF + 'end;';
  AUX_CLASS = '  /// <summary>A part of a port, with a note.</summary>' + LF + '  TDemoGageAux = class(TComponent)' + LF + '  private' + LF
    + '    FNote: string;' + LF + '  public' + LF + '    /// <summary>The note.</summary>' + LF + '    property Note: string read FNote write FNote;' + LF
    + '  end;' + LF + LF;
  AUX_CTOR = '  TDemoGageAux.Create(Self).Note := ''first note'';' + LF;
  TAGS: array[0..2] of string = ('m1', 'm2', 'm3');
  C_N1 = 'n1 a hard cast with no member after it still refuses (type-cast), nothing planned';
  C_PC1A = 'pc1a the applied copy holds an Aux Note getter';
  C_PC1B = 'pc1b the broken getter builds and its stdout DIFFERS';
  DETAIL_MAX = 1500;
  OUTCOME = '"rolled_back"'; { from here on the answer says what became of the change, its re-index and its check }

function IfacesOf(const pTag: string): TArray<string>;
begin
  if pTag = 'm3' then
    Result:= ['IDemoGagePortSurface']
  else
    Result:= ['IDemoGageAuxSurface', 'IDemoGagePortSurface'];
end;

/// <summary>The 6 check names of one accepted case, in print order.</summary>
function AcceptedIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + '.0 the untouched copy builds, its stdout shows the case ran',
    pTag + '.1 planned by member hand-over, interfaces ' + string.Join(' + ', IfacesOf(pTag)) + ', no refusal',
    pTag + '.2 --fix --apply: exit 0, no refusal',
    pTag + '.3 the applied copy builds (independent msbuild); stdout + stderr byte-identical',
    pTag + '.4 the consumer code names no class of the edge', pTag + '.5 no cycle after a re-index'];
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in TAGS do
    Result:= Result + AcceptedIds(T);
  Result:= Result + [C_N1, C_PC1A, C_PC1B];
end;

constructor THardcast.Create(pFx: TT4e6Fx; pRec: TC4Rec; const pLib: string);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FLib:= pLib;
end;

/// <summary>Add-Aux of the runner.</summary>
procedure AddAux(const pRoot: string);
begin
  var Gp: string:= TPath.Combine(pRoot, 'DemoGagePort.pas');
  TT170ai.EditText(Gp, PORT_DECL, AUX_CLASS + PORT_DECL);
  TT170ai.EditText(Gp, PORT_CTOR, PORT_CTOR + AUX_CTOR);
end;

function THardcast.NewCase(const pTag, pCase: string): THcProj;
begin
  Result.Root:= FFx.P(pTag);
  TT170ai.CopyFixture(FIXTURE, Result.Root);
  var Ui: string:= TPath.Combine(Result.Root, 'DemoUIConnect.pas');
  if pCase = 'm1' then  // dl:ok string-if-chain@7265 -- REVIEWED 2026-12-18 TESTCONVAI: the twin replays the runner script check for check in the runner order, so splitting it or sharing helpers would separate a check from the runner step it mirrors
  begin
    AddAux(Result.Root);
    TT170ai.EditText(Ui, ATTACH_OLD, ATTACH_VAR + IS_AS_HEAD + UI_LOG + AUX_LOOP + 'end;');
  end
  else if pCase = 'm2' then
  begin
    AddAux(Result.Root);
    TT170ai.EditText(Ui, ATTACH_OLD, ATTACH_VAR + CAST_HEAD + CAST_LOG + AUX_LOOP + 'end;');
    TT170ai.EditText(Ui, ONDATA_OLD, ONDATA_CAST);
  end
  else if pCase = 'm3' then
  begin
    TT170ai.EditText(Ui, ATTACH_OLD, 'procedure TDemoUIConnect.Attach;' + LF + 'begin' + LF + CAST_HEAD + CAST_LOG + 'end;');
    TT170ai.EditText(Ui, ONDATA_OLD, ONDATA_CAST);
  end
  else
  begin
    AddAux(Result.Root);
    TT170ai.EditText(Ui, ATTACH_OLD, ATTACH_VAR + IS_AS_HEAD + UI_LOG + N1_LOOP);
  end;
  Result.Dproj:= TPath.Combine(Result.Root, NAME + '.dproj');
  Result.Db:= Result.Root + '.sqlite';
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', FLib]);
end;

function THardcast.Cli(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(pArgs).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function THardcast.Plan(const pP: THcProj): string;
begin
  Result:= Cli(['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', FLib]);
end;

function THardcast.CycleLeft(const pP: THcProj): string;
begin
  FFx.Run(['index', '--project', pP.Dproj, '--db', pP.Db, '--library-db', FLib]);
  Result:= Cli(['cycles', '--db', pP.Db, '--library-db', 'none']);
end;

function THardcast.Accepted(const pTag: string; const pIfaces: array of string; const pNoClass, pExpect: string): THcProj;
begin
  var I: TArray<string>:= AcceptedIds(pTag);
  var B: THcProj:= NewCase(pTag + '-base', pTag);
  var Errs: string;
  var B0: Boolean:= TT170ai.Build(FFx, B.Root, B.Dproj, Errs);
  var Out0: string:= TT170ai.ProgramOut(B.Root, NAME, True);
  FRec.Add(I[0], B0 and Out0.Contains(pExpect), Errs + ' [' + Out0 + ']');
  Result:= NewCase(pTag + '-edit', pTag);
  var Pl: string:= Plan(Result);
  var All: Boolean:= True;
  for var F: string in pIfaces do
    if not C4Rx(Pl, '(?m)^\s*' + F + ' = interface') then
      All:= False;
  FRec.Add(I[1], All and C4Rx(Pl, 'member hand-over through an extracted interface') and not C4Rx(Pl, 'Fix it: not available'), Pl);
  var Ap: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--apply', '--build-timeout', '1800', '--project',
    Result.Dproj, '--db', Result.Db, '--library-db', FLib, '--format', 'json'], FFx.Work);
  var Refusals: Integer:= 0;
  var J: TJSONValue:= TJSONValue.ParseJSONValue(Ap.StdOut.Trim);
  try
    if (J <> nil) and (J.FindValue('cycles') is TJSONArray) then
      for var C: TJSONValue in TJSONArray(J.FindValue('cycles')) do
        if C.FindValue('refusals') is TJSONArray then
          Inc(Refusals, TJSONArray(C.FindValue('refusals')).Count);
  finally
    J.Free;
  end;
  FRec.Add(I[2], (Ap.ExitCode = 0) and (Refusals = 0), 'exit=' + Ap.ExitCode.ToString + ' ' + Copy(Ap.StdOut, Max(0, Ap.StdOut.IndexOf(OUTCOME)) + 1, DETAIL_MAX));
  var B1: Boolean:= TT170ai.Build(FFx, Result.Root, Result.Dproj, Errs);
  var Out1: string:= TT170ai.ProgramOut(Result.Root, NAME, True);
  FRec.Add(I[3], B1 and (Out0 <> AI_NO_EXE) and (Out1 = Out0), Errs + ' before=[' + Out0 + '] after=[' + Out1 + ']');
  var Ui: string:= '';
  for var Ln: string in TT4e6.Lines(TFile.ReadAllText(TPath.Combine(Result.Root, 'DemoUIConnect.pas'), TEncoding.ASCII)) do
    Ui:= Ui + TRegEx.Replace(TRegEx.Replace(Ln, '//.*$', ''), '''[^'']*''', '''''') + LF;
  FRec.Add(I[4], not C4Rx(Ui, pNoClass), Ui);
  var Left: string:= CycleLeft(Result);
  FRec.Add(I[5], C4Rx(Left, 'No circular unit dependencies found\.'), Left);
end;

procedure THardcast.Run;
begin
  Accepted('m1', IfacesOf('m1'), '\bTDemoGage(Aux|Port)\b', 'aux first note');
  var P2: THcProj:= Accepted('m2', IfacesOf('m2'), '\bTDemoGage(Aux|Port)\b', 'aux first note');
  Accepted('m3', IfacesOf('m3'), '\bTDemoGagePort\b', 'ui connected');
  var N: THcProj:= NewCase('n1', 'n1');
  var Np: string:= Plan(N);
  FRec.Add(C_N1, C4Rx(Np, 'refused: type-cast') and C4Rx(Np, 'Fix it: not available'), Np);
  var Out0: string:= TT170ai.ProgramOut(P2.Root, NAME, True);
  var Gp: string:= TPath.Combine(P2.Root, 'DemoGagePort.pas');
  var Gt: string:= TFile.ReadAllText(Gp, TEncoding.ASCII);
  var M: TMatch:= TRegEx.Match(Gt, 'function TDemoGageAux\.\w*Note\w*: string;'#13#10'begin'#13#10'  Result := [^;]+;', [roSingleLine]);
  FRec.Add(C_PC1A, M.Success);
  if M.Success then
  begin
    TFile.WriteAllText(Gp, Gt.Replace(M.Value, TRegEx.Replace(M.Value, 'Result := [^;]+;', 'Result := '''';')), TEncoding.ASCII);
    var Errs: string;
    var Bc: Boolean:= TT170ai.Build(FFx, P2.Root, P2.Dproj, Errs);
    var OutC: string:= TT170ai.ProgramOut(P2.Root, NAME, True);
    FRec.Add(C_PC1B, Bc and (OutC <> AI_NO_EXE) and (OutC <> Out0), Errs + ' [' + OutC + ']');
  end
  else
    FRec.Add(C_PC1B, False, 'not reached: pc1a failed');
end;

procedure TDLT170aiCyclefixHardcastMulticlassDccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT170ai.CanRun then
  begin
    FSkip:= 'SKIP: no rsvars.bat or no platform library DB';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t170aihardcast');
  try
    try
      var Lib: string:= Fx.P('library-copy.sqlite');
      TFile.Copy(TT170ai.LibraryDb, Lib, True);
      var S: THardcast:= THardcast.Create(Fx, FRec, Lib);
      try
        S.Run;
      finally
        S.Free;
      end;
    except
      on E: Exception do
        TT4e6.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT170aiCyclefixHardcastMulticlassDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170aiCyclefixHardcastMulticlassDccTest.T170aiCyclefixHardcastMulticlassDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T170aiCyclefixHardcastMulticlassDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT170aiCyclefixHardcastMulticlassDccTest);

end.
