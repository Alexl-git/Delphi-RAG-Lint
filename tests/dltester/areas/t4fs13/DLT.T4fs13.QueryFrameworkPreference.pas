unit DLT.T4fs13.QueryFrameworkPreference;

/// <summary>Twin of run_query_framework_preference.ps1: a bare-name lookup (`query --name TEdit`) prefers the GUI framework the run's own single project index uses (Vcl first / FMX last, shared ground in the middle, FMX project flips it), and reports the tie untouched when the run names no project, a project writes both frameworks equally, or two project indexes are scanned. Every case asserts the row count is unchanged (reorder, never filter).</summary>
/// <remarks>Twin of run_query_framework_preference.ps1. 20 checks as the runner (1:1; the 4 fixture index checks are 4 ids, the 'still three rows' control prints twice). The runner uses an ENGINE COPY whose own drag-lint.json names library-Test.sqlite as a library section; the twin spawns the same kind of copy in its scratch folder. No real DB is opened. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_framework_preference.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13QueryFrameworkPreferenceTest = class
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
    procedure T1FrameworkPrefCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

const
  TimeoutMs = 180000;
  IdFiltered2 = 'control: nothing was FILTERED -- still three rows [2]';

type
  TProbe = class
  strict private
    FExe: string;
    FCwd: string;
    FLastExit: Integer;
  public
    constructor Create(const pExe, pCwd: string);
    function Run(const pArgs: array of string): TDLProcResult;
    function QNames(const pDbs: array of string): TArray<string>;
    property LastExit: Integer read FLastExit;
  end;

constructor TProbe.Create(const pExe, pCwd: string);
begin
  inherited Create;
  FExe:= pExe;
  FCwd:= pCwd;
end;

function TProbe.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(FExe, pArgs, FCwd, TimeoutMs);
end;

function TProbe.QNames(const pDbs: array of string): TArray<string>;
begin
  Result:= nil;
  var A: TArray<string>:= ['query', '--name', 'TEdit'];
  for var D: string in pDbs do
    A:= A + ['--db', TT4fDb.Guard(D)];
  A:= A + ['--json', '--quiet'];
  var R: TDLProcResult:= Run(A);
  FLastExit:= R.ExitCode;
  var Json: string:= '';
  for var L: string in R.StdOut.Replace(#13, '').Split([#10]) do
    if not L.TrimLeft.StartsWith('(') then
      Json:= Json + L + #10;
  if Json.Trim = '' then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Json);
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        Result:= Result + [(E as TJSONObject).GetValue('qualified_name').Value]
    else if V is TJSONObject then
      Result:= [TJSONObject(V).GetValue('qualified_name').Value];
  finally
    V.Free;
  end;
end;

function At(const pA: TArray<string>; pIndex: Integer): string;
begin
  var I: Integer:= if pIndex < 0 then Length(pA) + pIndex else pIndex;
  Result:= if (I >= 0) and (I < Length(pA)) then pA[I] else '';
end;

function Order(const pA: TArray<string>): string;
begin
  Result:= string.Join(', ', pA);
end;

function LibUnit(const pName: string): string;
begin
  Result:= string.Join(#13#10, ['unit ' + pName + ';', '', 'interface', '', 'type', '  TEdit = class(TObject)', '  public', '    procedure Clear;',
    '  end;', '', 'implementation', '', 'procedure TEdit.Clear;', 'begin', 'end;', '', 'end.']);
end;

function AppUnit(const pName, pUses, pType: string): string;
begin
  Result:= string.Join(#13#10, ['unit ' + pName + ';', '', 'interface', '', 'uses', '  ' + pUses + ';', '', 'type', '  ' + pType + ' = class(TObject)',
    '  public', '    procedure Run;', '  end;', '', 'implementation', '', 'procedure ' + pType + '.Run;', 'begin', 'end;', '', 'end.']);
end;

procedure TDLT4fs13QueryFrameworkPreferenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-fwpref');
  try
    var Work: string:= Fx.Work;
    var EngDir: string:= TPath.Combine(Work, 'eng');
    var Exe: string:= TT4s13.EngineCopy(EngDir);
    TT4s13.WriteManifest(EngDir, '{"settings":{"defaultPlatform":"Win32","maxJobs":1},"indexes":{"outDir":"' + Work.Replace('\', '/') +
      '","sections":[{"name":"Lib","db":"library-Test.sqlite","source":"registry-libraries","platforms":["Win32"]}]}}');
    var Probe: TProbe:= TProbe.Create(Exe, Work);
    try
      var LibSrc: string:= TPath.Combine(Work, 'libsrc');
      TT4s13.WriteAscii(TPath.Combine(LibSrc, 'Vcl.StdCtrls.pas'), LibUnit('Vcl.StdCtrls'));
      TT4s13.WriteAscii(TPath.Combine(LibSrc, 'FMX.Edit.pas'), LibUnit('FMX.Edit'));
      TT4s13.WriteAscii(TPath.Combine(LibSrc, 'Shared.Common.pas'), LibUnit('Shared.Common'));
      var VclSrc: string:= TPath.Combine(Work, 'vclsrc');
      TT4s13.WriteAscii(TPath.Combine(VclSrc, 'VclApp.pas'), AppUnit('VclApp', 'System.Classes, Vcl.StdCtrls, Vcl.Forms, Vcl.Controls', 'TVclThing'));
      var FmxSrc: string:= TPath.Combine(Work, 'fmxsrc');
      TT4s13.WriteAscii(TPath.Combine(FmxSrc, 'FmxApp.pas'), AppUnit('FmxApp', 'System.Classes, FMX.Edit, FMX.Forms, FMX.Types', 'TFmxThing'));
      var BothSrc: string:= TPath.Combine(Work, 'bothsrc');
      TT4s13.WriteAscii(TPath.Combine(BothSrc, 'BothApp.pas'), AppUnit('BothApp', 'System.Classes, Vcl.StdCtrls, Vcl.Forms, FMX.Edit, FMX.Forms', 'TBothThing'));

      var LibDb: string:= TPath.Combine(Work, 'library-Test.sqlite');
      var VclDb: string:= TPath.Combine(Work, 'vclproj.sqlite');
      var FmxDb: string:= TPath.Combine(Work, 'fmxproj.sqlite');
      var BothDb: string:= TPath.Combine(Work, 'bothproj.sqlite');
      var Pairs: array[0..3, 0..1] of string;
      Pairs[0, 0]:= LibSrc;  Pairs[0, 1]:= LibDb;  // dl:ok multiple-statements-per-line@6b6c -- REVIEWED 2026-12-09 DTEST4F: one-line statement group mirrors the runner's one-line form; behaviour identical
      Pairs[1, 0]:= VclSrc;  Pairs[1, 1]:= VclDb;  // dl:ok multiple-statements-per-line@d8c2 -- REVIEWED 2026-12-09 DTEST4F: one-line statement group mirrors the runner's one-line form; behaviour identical
      Pairs[2, 0]:= FmxSrc;  Pairs[2, 1]:= FmxDb;  // dl:ok multiple-statements-per-line@1139 -- REVIEWED 2026-12-09 DTEST4F: one-line statement group mirrors the runner's one-line form; behaviour identical
      Pairs[3, 0]:= BothSrc; Pairs[3, 1]:= BothDb;  // dl:ok multiple-statements-per-line@b513 -- REVIEWED 2026-12-09 DTEST4F: one-line statement group mirrors the runner's one-line form; behaviour identical
      for var I: Integer:= 0 to 3 do  // dl:ok magic-literal@64dd -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
      begin
        var R: TDLProcResult:= Probe.Run(['index', Pairs[I, 0], '--db', TT4fDb.Guard(Pairs[I, 1]), '--quiet']);
        FRec.Add('index ' + ExtractFileName(Pairs[I, 1]), R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + '; ' + R.Both);
      end;

      // POSITIVE CONTROL -- no project context
      var Bare: TArray<string>:= Probe.QNames([LibDb]);
      var BareExit: Integer:= Probe.LastExit;
      FRec.Add('precondition: the library fixture declares TEdit three times', Length(Bare) = 3, 'rows=' + IntToStr(Length(Bare)) + ' [' + Order(Bare) + ']');  // dl:ok magic-literal@e915 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
      FRec.Add('ASSERT: with NO project context the FMX row is still first (ORDER BY qualified_name)', SameText(At(Bare, 0), 'FMX.Edit.TEdit'), 'first=' + At(Bare, 0));
      FRec.Add('control: the bare lookup exits 0', BareExit = 0, 'exit=' + IntToStr(BareExit));

      // a VCL project
      var Vcl: TArray<string>:= Probe.QNames([LibDb, VclDb]);
      FRec.Add('ASSERT: Vcl.StdCtrls.TEdit is first', SameText(At(Vcl, 0), 'Vcl.StdCtrls.TEdit'), 'order=[' + Order(Vcl) + ']');
      FRec.Add('ASSERT: FMX.Edit.TEdit is LAST -- the rejected framework, not merely not-first', SameText(At(Vcl, -1), 'FMX.Edit.TEdit'), 'order=[' + Order(Vcl) + ']');
      FRec.Add('ASSERT: shared ground stays in the MIDDLE, ahead of the rejected framework', SameText(At(Vcl, 1), 'Shared.Common.TEdit'), 'order=[' + Order(Vcl) + ']');
      FRec.Add('control: nothing was FILTERED -- still three rows', Length(Vcl) = 3, 'rows=' + IntToStr(Length(Vcl)));  // dl:ok magic-literal@932b -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity

      // an FMX project
      var Fmx: TArray<string>:= Probe.QNames([LibDb, FmxDb]);
      FRec.Add('ASSERT: FMX.Edit.TEdit is first', SameText(At(Fmx, 0), 'FMX.Edit.TEdit'), 'order=[' + Order(Fmx) + ']');
      FRec.Add('ASSERT: Vcl.StdCtrls.TEdit is LAST', SameText(At(Fmx, -1), 'Vcl.StdCtrls.TEdit'), 'order=[' + Order(Fmx) + ']');
      FRec.Add('ASSERT: shared ground stays in the MIDDLE here too', SameText(At(Fmx, 1), 'Shared.Common.TEdit'), 'order=[' + Order(Fmx) + ']');
      FRec.Add(IdFiltered2, Length(Fmx) = 3, 'rows=' + IntToStr(Length(Fmx)));  // dl:ok magic-literal@b1c9 -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
      FRec.Add('ASSERT: the two project cases disagree, so the project is what decided', not SameText(At(Vcl, 0), At(Fmx, 0)), 'vcl-first=' + At(Vcl, 0) + ' fmx-first=' + At(Fmx, 0));

      // a tie
      var Both: TArray<string>:= Probe.QNames([LibDb, BothDb]);
      FRec.Add('ASSERT: a tied project leaves the order exactly as the no-context case', SameText(string.Join('|', Both), string.Join('|', Bare)),
        'tied=[' + Order(Both) + '] bare=[' + Order(Bare) + ']');

      // two project indexes
      var Amb: TArray<string>:= Probe.QNames([LibDb, VclDb, FmxDb]);
      FRec.Add('ASSERT: two candidate projects leave the order untouched', SameText(string.Join('|', Amb), string.Join('|', Bare)),
        'ambiguous=[' + Order(Amb) + '] bare=[' + Order(Bare) + ']');

      // controls
      var One: TDLProcResult:= Probe.Run(['query', '--name', 'TVclThing', '--db', LibDb, '--db', VclDb, '--json', '--quiet']);
      var OneRows: Integer:= 0;
      var OneQn: string:= '';
      var Json: string:= '';
      for var L: string in One.StdOut.Replace(#13, '').Split([#10]) do
        if not L.TrimLeft.StartsWith('(') then Json:= Json + L + #10;
      var V: TJSONValue:= TJSONObject.ParseJSONValue(Json);
      try
        if V is TJSONArray then
        begin
          OneRows:= TJSONArray(V).Count;
          if OneRows > 0 then OneQn:= (TJSONArray(V).Items[0] as TJSONObject).GetValue('qualified_name').Value;
        end;
      finally
        V.Free;
      end;
      FRec.Add('control: a single-match name is unaffected and still exits 0', (One.ExitCode = 0) and (OneRows = 1) and SameText(OneQn, 'VclApp.TVclThing'),
        'exit=' + IntToStr(One.ExitCode) + ' rows=' + IntToStr(OneRows));
      var Zero: TDLProcResult:= Probe.Run(['query', '--name', 'TNoSuchThingAnywhere', '--db', LibDb, '--db', VclDb, '--exact', '--json', '--quiet']);
      FRec.Add('control: zero hits still exits 1', Zero.ExitCode = 1, 'exit=' + IntToStr(Zero.ExitCode));
    finally
      Probe.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13QueryFrameworkPreferenceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13QueryFrameworkPreferenceTest.T1FrameworkPrefCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FrameworkPrefCheck', ['index library-Test.sqlite', 'index vclproj.sqlite', 'index fmxproj.sqlite', 'index bothproj.sqlite',
    'precondition: the library fixture declares TEdit three times', 'ASSERT: with NO project context the FMX row is still first (ORDER BY qualified_name)',
    'control: the bare lookup exits 0', 'ASSERT: Vcl.StdCtrls.TEdit is first', 'ASSERT: FMX.Edit.TEdit is LAST -- the rejected framework, not merely not-first',
    'ASSERT: shared ground stays in the MIDDLE, ahead of the rejected framework', 'control: nothing was FILTERED -- still three rows',
    'ASSERT: FMX.Edit.TEdit is first', 'ASSERT: Vcl.StdCtrls.TEdit is LAST', 'ASSERT: shared ground stays in the MIDDLE here too', IdFiltered2,
    'ASSERT: the two project cases disagree, so the project is what decided', 'ASSERT: a tied project leaves the order exactly as the no-context case',
    'ASSERT: two candidate projects leave the order untouched', 'control: a single-match name is unaffected and still exits 0', 'control: zero hits still exits 1']);
  TDUnitX.RegisterTestFixture(TDLT4fs13QueryFrameworkPreferenceTest);

end.
