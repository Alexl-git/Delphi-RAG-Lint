unit DLT.V280flow28.Deadlock;

/// <summary>2.8 FLOW28, rule main-thread-deadlock: the main thread waits without a time limit for a lock or a thread, and the
/// worker that holds the lock (or is that thread) needs the main thread first, by Synchronize or SendMessage.</summary>
/// <remarks>The finding stands on the line marked WAIT and names the line marked NEED. RED on the base: the fire_ rows, the rule is
/// not known there. The silent_ rows differ from a firing one in one point each. Category v280flow28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The rule on one small project with a form and a thread per case.</summary>
  [TestFixture]
  [Category('v280flow28')]
  TDLTV280DeadlockTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once, runs lint-all and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure DeadlockCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

// positive-control: main-thread-deadlock
const
  RULE = 'main-thread-deadlock';
  FIRES: array[0..11] of string = ('Plain', 'Guarded', 'Api', 'Deep', 'Monitor', 'Thread', 'Field', 'Static', 'Wrapped', 'List', 'Callback', 'Chain');
  SHOWN = 300;   { characters of the output in a failure }
  SILENT: array[0..16] of string = ('Queued', 'Posted', 'Released', 'Other', 'Tried', 'Timed', 'Joined', 'MonitorTimed',
    'NeverMade', 'Objects', 'Aware', 'Local', 'SameName', 'Idle', 'Unwrapped', 'Branch', 'Sibling');

/// <summary>Place of the line that ends with a mark, as `file:line`; the mark itself when there is none.</summary>
function PlaceOf(const pFolder, pMark: string): string;
begin
  Result:= pMark;
  for var F: string in TDirectory.GetFiles(pFolder, '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].EndsWith(pMark) then Exit(Format('%s:%d', [ExtractFileName(F), I + 1]));
  end;
end;

/// <summary>The findings as `file:line message`, one a line; pParsed is False when the answer holds no array.</summary>
/// <remarks>pOut is stdout and stderr together, so the array is cut out of it.</remarks>
function Findings(const pOut: string; out pParsed: Boolean): string;
begin
  Result:= '';
  var First: Integer:= pOut.IndexOf('[');
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(First, pOut.LastIndexOf(']') - First + 1));
  try
    pParsed:= Doc is TJSONArray;
    if not pParsed then Exit;
    for var F: TJSONValue in TJSONArray(Doc) do
      if F.GetValue<string>('rule', '') = RULE then
        Result:= Result + Format('%s:%d %s'#10, [ExtractFileName(F.GetValue<string>('file_path', '')), F.GetValue<Integer>('start_line', 0),
          F.GetValue<string>('message', '')]);
  finally
    Doc.Free;
  end;
end;

/// <summary>Adds a worker whose lock comes through a chain of routines that each call the next one twice.</summary>
/// <remarks>One chain takes GChain, the other gives back a lock that the worker never took. A reader that keeps one entry per
/// call has 2 to the power of CHAIN_LEVELS entries. The depth is below 40 so that such a reader fails here and does not take
/// the memory of the whole machine.</remarks>
procedure AddChain(const pFolder: string);
const
  CHAIN_LEVELS = 20;
  HEAD = 'unit uChain;'#10#10'interface'#10#10'uses'#10'  Classes, SyncObjs;'#10#10'type'#10'  TChainWork = class(TThread)'#10'  private'#10 +
    '    procedure ShowDone;'#10'  public'#10'    procedure Execute; override;'#10'  end;'#10#10'var'#10'  GChain: TCriticalSection;'#10 +
    '  GDrop: TCriticalSection;'#10#10'implementation'#10#10'procedure Take0;'#10'begin'#10'  GChain.Enter;'#10'end;'#10#10 +
    'procedure Drop0;'#10'begin'#10'  GDrop.Leave;'#10'end;'#10#10;
  LEVEL = 'procedure %0:s%1:d;'#10'begin'#10'  %0:s%2:d;'#10'  %0:s%2:d;'#10'end;'#10#10;
  TAIL = 'procedure TChainWork.ShowDone;'#10'begin'#10'end;'#10#10'procedure TChainWork.Execute;'#10'begin'#10'  Take%0:d;'#10'  Drop%0:d;'#10 +
    '  Synchronize(ShowDone); // NEED Chain'#10'  GChain.Leave;'#10'end;'#10#10'end.'#10;

  procedure Change(const pFile, pOld, pNew: string);
  begin
    var Path: string:= TPath.Combine(pFolder, pFile);
    var Text: string:= TFile.ReadAllText(Path);
    Assert.IsTrue(Text.Contains(pOld), 'the fixture has no ' + pOld);
    TFile.WriteAllText(Path, Text.Replace(pOld, pNew), TEncoding.ASCII);
  end;

begin
  var Text: string:= HEAD;
  for var Name: string in ['Take', 'Drop'] do
    for var I: Integer:= 1 to CHAIN_LEVELS do Text:= Text + Format(LEVEL, [Name, I, I - 1]);
  TFile.WriteAllText(TPath.Combine(pFolder, 'uChain.pas'), (Text + Format(TAIL, [CHAIN_LEVELS])).Replace(#10, #13#10), TEncoding.ASCII);
  Change('DeadDemo.dpr', '  uWork in ', '  uChain in ''uChain.pas'','#13#10'  uWork in ');
  Change('uMain.pas', '  uLocks, uOther;', '  uLocks, uOther, uChain;');
  Change('uMain.pas', '  TPlainWork.Create(False);', '  TChainWork.Create(False);'#13#10'  TPlainWork.Create(False);');
  Change('uMain.pas', '  GPlain.Enter; // WAIT Plain', '  GChain.Enter; // WAIT Chain'#13#10'  GChain.Leave;'#13#10'  GPlain.Enter; // WAIT Plain');
end;

procedure TDLTV280DeadlockTest.SetupFixture;
var
  Parsed: Boolean;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280dead');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas\v280flow28\fixture\dead')) do
      TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    AddChain(Fx.P('src'));
    var Db: string:= Fx.P('dead.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\DeadDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('dead_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    Fx.OutOnly:= True; { the warning about the platform library names a setting with [..] }
    R:= Fx.Run(['lint-all', '--db', Db, '--json', '--quiet', '--rule', RULE]);
    var Found: string:= Findings(R.Out, Parsed);
    for var Id: string in FIRES do
    begin
      var At: string:= PlaceOf(Fx.P('src'), '// WAIT ' + Id) + ' ';
      var Need: string:= PlaceOf(Fx.P('src'), '// NEED ' + Id);
      var Hits: Integer:= 0;
      for var Line: string in Found.Split([#10]) do
        if Line.StartsWith(At) and Line.Contains(Need) then Inc(Hits);
      FRec.Add('fire_' + Id, Hits = 1, Format('%d finding(s) at %swith %s in: %s', [Hits, At, Need, Found]));
    end;
    for var Id: string in SILENT do
      FRec.Add('silent_' + Id, Parsed and not Found.Contains('btn' + Id + 'Click') and not Found.Contains('T' + Id + 'Work'), Found + R.Out.Substring(0, SHOWN));
    R:= Fx.Run(['lint-all', '--db', Db, '--json', '--quiet']);
    Found:= Findings(R.Out, Parsed);
    FRec.Add('dead_off_by_default', Parsed and (Found = ''), Found);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280DeadlockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280DeadlockTest.DeadlockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['dead_index', 'dead_off_by_default'];
  for var Id: string in FIRES do Result:= Result + ['fire_' + Id];
  for var Id: string in SILENT do Result:= Result + ['silent_' + Id];
end;

initialization
  TC4Registry.Add('DeadlockCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV280DeadlockTest);

end.
