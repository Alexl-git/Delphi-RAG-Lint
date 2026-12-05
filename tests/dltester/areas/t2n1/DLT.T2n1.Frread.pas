unit DLT.T2n1.Frread;

/// <summary>Twin of run_v160_FRREAD_cli.ps1: `repo read-grid` end to end on tests\fieldrepo\gridread\uGridRead.dfm and a fresh repository (usage and failure exit codes, the dry-run JSON, the repository untouched by a dry run, a --select of another plan refused, --apply with a backup, a second read with no change, the text output).</summary>
/// <remarks>Same checks and expectations as the runner (ids C0..C7). The engine runs in-process (TDLEngine), stdout only (the runner discards stderr). Scratch folder from TC4Fx. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_FRREAD_cli.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1FrreadTest = class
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
    procedure N1FrreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

/// <summary>The objects of an array field whose key equals a value.</summary>
function Pick(pJ: TJSONValue; const pPath, pKey, pValue: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pJ, pPath) do
    if SameText(C4Str(O, pKey), pValue) then
      Result:= Result + [O];
end;

/// <summary>Runs one repo verb and returns exit code and stdout (stderr is discarded).</summary>
function Eng(pFx: TC4Fx; const pArgs: array of string; out pCode: Integer): string;
begin
  var R: TDLRunResult:= TTwinKit.Eng(pFx, pArgs);
  pCode:= R.ExitCode;
  Result:= R.StdOut;
end;

/// <summary>Parses the JSON object of an engine output (nil when none); the caller frees it.</summary>
function JsonOf(const pOut: string): TJSONValue;
begin
  var A: Integer:= pOut.IndexOf('{');
  var B: Integer:= pOut.LastIndexOf('}');
  Result:= nil;
  if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(pOut.Substring(A, B - A + 1));
end;

procedure TDLT2n1FrreadTest.SetupFixture;  // dl:ok cyclomatic-complexity@3ae3 -- REVIEWED 2026-12-04 DTEST2n: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nfrread');
  try
    TTwinKit.CopyOne(Fx, 'tests\fieldrepo\gridread\uGridRead.dfm', '');
    var Dfm: string:= Fx.P('uGridRead.dfm');
    var Repo: string:= Fx.P('fields.dlrepo');
    var Code: Integer;
    var Txt: string;
    Eng(Fx, ['repo', 'init', '--repo', Repo], Code);
    FRec.Add('C0 repo init', Code = 0, 'exit ' + IntToStr(Code));
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo], Code);
    FRec.Add('C1 no --dfm = exit 2', Code = 2, 'exit ' + IntToStr(Code));
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--from', 'tvNope'], Code);
    FRec.Add('C1 unknown view = exit 1', Code = 1, 'exit ' + IntToStr(Code));
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--from', 'tvBanded'], Code);
    FRec.Add('C1 banded view = exit 0', Code = 0, 'exit ' + IntToStr(Code));
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Fx.P('none.dfm')], Code);
    FRec.Add('C1 missing DFM = exit 1', Code = 1, 'exit ' + IntToStr(Code));

    var Before: string:= TTwinKit.HashOf(Repo);
    Txt:= Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--json'], Code);
    FRec.Add('C2 dry run exit 0', Code = 0, 'exit ' + IntToStr(Code));
    var J: TJSONValue:= JsonOf(Txt);
    try
      FRec.Add('C2 one JSON object', J <> nil, Txt);
      if J <> nil then
      begin
        FRec.Add('C2 verb / mode / form', (C4Str(J, 'verb') = 'read-grid') and (C4Str(J, 'mode') = 'dry-run') and (C4Str(J, 'form') = 'frmGridRead'), C4Str(J, 'verb') + ' ' + C4Str(J, 'mode') + ' ' + C4Str(J, 'form'));
        FRec.Add('C2 dfm absolute', SameText(C4Str(J, 'dfm'), Dfm), C4Str(J, 'dfm'));
        FRec.Add('C2 plan id', TRegEx.IsMatch(C4Str(J, 'plan'), '^[0-9a-f]{16}$'), C4Str(J, 'plan'));
        FRec.Add('C2 three views (1.61: the banded view is read)', C4Len(J, 'views') = 3, IntToStr(C4Len(J, 'views')));  // dl:ok magic-literal@014b -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
        var Tv: TArray<TJSONObject>:= Pick(J, 'views', 'view', 'tvOrders');
        var Db: TArray<TJSONObject>:= Pick(J, 'views', 'view', 'DBGrid1');
        var HasViews: Boolean:= (Length(Tv) > 0) and (Length(Db) > 0);
        FRec.Add('C2 tvOrders / DBGrid1 present', HasViews, 'views missing');
        if HasViews then
        begin
          var Cols: TArray<TJSONObject>:= C4Objs(Tv[0], 'columns');
          FRec.Add('C2 tvOrders class / dataset / table', (C4Str(Tv[0], 'class') = 'TcxGridDBTableView') and (C4Str(Tv[0], 'dataset') = 'memOrders') and (C4Str(Tv[0], 'table') = 'ORDERS'), C4Str(Tv[0], 'class') + ' ' + C4Str(Tv[0], 'dataset') + ' ' + C4Str(Tv[0], 'table'));
          FRec.Add('C2 tvOrders four columns', Length(Cols) = 4, IntToStr(Length(Cols)));  // dl:ok magic-literal@fedf -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
          if Length(Cols) = 4 then  // dl:ok magic-literal@1640 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
          begin
            var Q: TJSONObject:= Cols[0];
            FRec.Add('C2 QTY column cells', (C4Str(Q, 'column') = 'tvOrdersQTY') and (C4Int(Q, 'index') = 0) and (C4Str(Q, 'field') = 'QTY') and (C4Str(Q, 'caption') = 'Qty') and (C4Int(Q, 'width') = 64) and (Q.FindValue('unbound') <> nil) and (C4Str(Q, 'unbound') = ''), Q.ToString);  // dl:ok boolean-expression-complexity@6727, magic-literal@6727 -- REVIEWED 2026-12-04 DTEST2n: one runner check kept as one expression; REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
            FRec.Add('C2 QTY editor', (C4Str(Q, 'propertiesClass') = 'TcxCalcEditProperties') and (C4Str(Q, 'properties') = 'Properties.DisplayFormat = ''0.00'''#13#10'Properties.OnChange = tvOrdersQTYPropertiesChange'), C4Str(Q, 'properties'));
            var Ev: TArray<TJSONObject>:= C4Objs(Q, 'events');
            FRec.Add('C2 QTY events', (Length(Ev) = 2) and (C4Str(Ev[1], 'event') = 'OnGetDisplayText') and (C4Str(Ev[1], 'handler') = 'tvOrdersQTYGetDisplayText'), 'events=' + IntToStr(Length(Ev)));
            FRec.Add('C2 STATUS unbound text', (C4Str(Cols[2], 'unbound') = 'text') and (C4Str(Cols[2], 'field') = 'STATUS'), Cols[2].ToString);
            FRec.Add('C2 IMG unbound graphic', C4Str(Cols[3], 'unbound') = 'graphic', Cols[3].ToString);
          end;
          var DbCols: TArray<TJSONObject>:= C4Objs(Db[0], 'columns');
          FRec.Add('C2 TDBGrid', (C4Str(Db[0], 'class') = 'TDBGrid') and (Length(DbCols) > 0) and (C4Str(DbCols[0], 'column') = 'Columns[0]') and (C4Str(DbCols[0], 'caption') = 'Id'), C4Str(Db[0], 'class'));
        end;
        FRec.Add('C2 change set dfm-to-repo, 10 changes', (C4Str(J, 'changeSet.direction') = 'dfm-to-repo') and (C4Int(J, 'changeSet.count') = 10), C4Str(J, 'changeSet.direction') + ' ' + C4Str(J, 'changeSet.count'));  // dl:ok magic-literal@e65a -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
        var Unb: Integer:= 0;
        for var Ch: TJSONObject in C4Objs(J, 'changeSet.changes') do
          if C4Str(Ch, 'target').StartsWith('DL_FIELDS_INFO ORDERS|', True) then
            Inc(Unb);
        FRec.Add('C2 two unbound entries', Unb = 2, IntToStr(Unb));
        FRec.Add('C2 nothing applied', (C4Int(J, 'applied') = 0) and (C4Str(J, 'written') = 'false') and (C4Len(J, 'backups') = 0), Txt);
        var Warned: Integer:= 0;
        for var W: string in C4Strs(J, 'warnings') do
          if W.Contains('tvBanded') then
            Inc(Warned);
        FRec.Add('C2 banded view no longer warned', Warned = 0, string.Join(' | ', C4Strs(J, 'warnings')));
      end;
    finally
      J.Free;
    end;
    FRec.Add('C2 repository untouched by the dry run', TTwinKit.HashOf(Repo) = Before);

    var Sel: string:= Fx.P('sel.txt');
    TFile.WriteAllText(Sel, '# plan 0123456789abcdef'#13#10'1'#13#10, TEncoding.ASCII);
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--select', Sel], Code);
    FRec.Add('C3 --select of another plan = exit 2', Code = 2, 'exit ' + IntToStr(Code));
    Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--select', Fx.P('nosel.txt')], Code);
    FRec.Add('C3 missing --select file = exit 2', Code = 2, 'exit ' + IntToStr(Code));
    FRec.Add('C3 repository untouched', TTwinKit.HashOf(Repo) = Before);

    Txt:= Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--apply', '--dry-run', '--json'], Code);
    J:= JsonOf(Txt);
    try
      FRec.Add('C4 --dry-run wins over --apply', (Code = 0) and (J <> nil) and (C4Int(J, 'applied') = 0) and (TTwinKit.HashOf(Repo) = Before), Txt);
    finally
      J.Free;
    end;

    Txt:= Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--apply', '--json'], Code);
    FRec.Add('C5 apply exit 0', Code = 0, 'exit ' + IntToStr(Code));
    J:= JsonOf(Txt);
    try
      FRec.Add('C5 applied 10, written, mode apply', (J <> nil) and (C4Int(J, 'applied') = 10) and (C4Str(J, 'written') = 'true') and (C4Str(J, 'mode') = 'apply'), Txt);  // dl:ok magic-literal@a6b4 -- REVIEWED 2026-12-04 DTEST2n: expected value copied from the runner check
      var Bk: TArray<string>:= (if J = nil then nil else C4Strs(J, 'backups'));
      FRec.Add('C5 one backup that exists', (Length(Bk) = 1) and TFile.Exists(Bk[0]), string.Join(' ', Bk));
    finally
      J.Free;
    end;
    FRec.Add('C5 repository changed', TTwinKit.HashOf(Repo) <> Before);

    Txt:= Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--json'], Code);
    J:= JsonOf(Txt);
    try
      FRec.Add('C6 second read: no change', (Code = 0) and (J <> nil) and (C4Int(J, 'changeSet.count') = 0), Txt);
    finally
      J.Free;
    end;

    Txt:= Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--from', 'tvOrders'], Code);
    FRec.Add('C7 text: view line, plan line, dry-run line', (Code = 0) and TRegEx.IsMatch(Txt, '^view tvOrders \(TcxGridDBTableView\) dataset memOrders -> ORDERS: 4 columns', [roMultiLine]) and TRegEx.IsMatch(Txt, '^# plan [0-9a-f]{16}', [roMultiLine]) and TRegEx.IsMatch(Txt, '^dry run: nothing written', [roMultiLine]), Txt);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1FrreadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1FrreadTest.N1FrreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N1FrreadCheck', ['C0 repo init', 'C1 no --dfm = exit 2', 'C1 unknown view = exit 1', 'C1 banded view = exit 0', 'C1 missing DFM = exit 1',
    'C2 dry run exit 0', 'C2 one JSON object', 'C2 verb / mode / form', 'C2 dfm absolute', 'C2 plan id', 'C2 three views (1.61: the banded view is read)', 'C2 tvOrders / DBGrid1 present',
    'C2 tvOrders class / dataset / table', 'C2 tvOrders four columns', 'C2 QTY column cells', 'C2 QTY editor', 'C2 QTY events', 'C2 STATUS unbound text', 'C2 IMG unbound graphic', 'C2 TDBGrid',
    'C2 change set dfm-to-repo, 10 changes', 'C2 two unbound entries', 'C2 nothing applied', 'C2 banded view no longer warned', 'C2 repository untouched by the dry run',
    'C3 --select of another plan = exit 2', 'C3 missing --select file = exit 2', 'C3 repository untouched', 'C4 --dry-run wins over --apply', 'C5 apply exit 0',
    'C5 applied 10, written, mode apply', 'C5 one backup that exists', 'C5 repository changed', 'C6 second read: no change', 'C7 text: view line, plan line, dry-run line']);
  TDUnitX.RegisterTestFixture(TDLT2n1FrreadTest);

end.
