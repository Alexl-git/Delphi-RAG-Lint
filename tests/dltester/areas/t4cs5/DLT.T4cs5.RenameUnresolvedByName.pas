unit DLT.T4cs5.RenameUnresolvedByName;

/// <summary>Twin of run_rename_unresolved_by_name.ps1 (E5): renaming Unit1.TA.Process to Run edits the bound ref (Unit3.pas:16 `A.Process`) but NOT an unbound ref (Unit3.pas:17 `ExtThing.Process`), even when no other indexed symbol carries the name: the unbound ref is a refused candidate named by a `drag-lint: note: ... refused [receiver-untyped]` line (J), --apply refuses with exit 2 and writes nothing, Unit2 stays byte-identical (A), and without Unit2 the edit set is the same and the note remains (P, lane 144).</summary>
/// <remarks>11 runner checks (2 preconditions read from the index with `sql`) -> 11 tests, 1:1. Spawned engine; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_unresolved_by_name.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameUnresolvedByNameTest = class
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
    procedure T1UnresolvedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

const
  IDS: array[0..10] of string = ('precondition: Unit3.pas:16 A.Process is bound', 'precondition: Unit3.pas:17 ExtThing.Process is unbound',
    'J json exits 0', 'J edit set is exact (no Unit3.pas:17, no Unit2)', 'J note names the candidate (E5, wired in CLI)',
    'A apply refuses (lane 144: exit 2, a candidate is not proved), naming it', 'A nothing written: the bound call too',
    'A Unit3 unbound candidate kept', 'A Unit2.pas byte-identical',
    'P edit set leaves the unbound ref out: no other bearer is no proof (lane 144)', 'P still noted as refused');
  EXPECTED = 'Unit1.pas:13,Unit1.pas:8,Unit3.pas:16';
  SRC_U1 = '''
    unit Unit1;

    interface

    type
      TA = class
      public
        procedure Process;
      end;

    implementation

    procedure TA.Process;
    begin
    end;

    end.
    ''';
  SRC_U2 = '''
    unit Unit2;

    interface

    type
      TB = class
      public
        procedure Process;
      end;

    implementation

    procedure TB.Process;
    begin
    end;

    end.
    ''';
  SRC_U3 = '''
    unit Unit3;

    interface

    procedure Go;

    implementation

    uses
      Unit1, ExtLib;

    procedure Go;
    var
      A: TA;
    begin
      A.Process;
      ExtThing.Process;
    end;

    end.
    ''';

/// <summary>The runner's Edit-Set: stdout without the engine's note / loaded lines, as a sorted `leaf:line` list.</summary>
function EditSet(const pStdOut: string): string;
begin
  var Body: string:= '';
  for var L: string in pStdOut.Replace(#13#10, #10).Split([#10]) do
    if not L.StartsWith('drag-lint: note:') and not L.StartsWith('(loaded') then
      Body:= Body + L + #10;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Body);  // dl:ok duplicate-code@d958 -- REVIEWED 2026-12-07 LINT168: twin of a runner script: the repeated block is the runner check shape transcribed 1:1, extracting it would break the map to the runner and couple unrelated twins
  try
    var Items: TList<string>:= TList<string>.Create;
    try
      if J is TJSONArray then
        for var E: TJSONValue in TJSONArray(J) do
          Items.Add(Format('%s:%d', [ExtractFileName(C4Str(E, 'file').Replace('/', '\')), C4Int(E, 'line')]));
      Items.Sort(TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareText(pA, pB);
        end));
      Result:= string.Join(',', Items.ToArray);
    finally
      Items.Free;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4cs5RenameUnresolvedByNameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5unresolved');
  try
    var NewFx: TProc<string, Boolean>:= procedure(pTag: string; pWithU2: Boolean)
      begin
        Fx.Put(pTag + '\src\Unit1.pas', SRC_U1);
        if pWithU2 then
          Fx.Put(pTag + '\src\Unit2.pas', SRC_U2);
        Fx.Put(pTag + '\src\Unit3.pas', SRC_U3);
        S5Go(Fx, Fx.P(pTag), ['index', Fx.P(pTag + '\src'), '--db', Fx.P(pTag + '\fx.sqlite')]);
      end;
    var Ren: TFunc<string, TArray<string>, TDLProcResult>:= function(pTag: string; pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['rename'];
        A:= A + pArgs + ['--db', Fx.P(pTag + '\fx.sqlite')];
        Result:= S5Go(Fx, Fx.P(pTag), A);
      end;
    var RenArgs: TArray<string>:= ['--kind', 'symbol', '--name', 'Unit1.TA.Process', '--to', 'Run'];
    // J
    NewFx('J', True);
    var Sq: string:= 'SELECT r.start_line AS l, r.symbol_id AS s FROM refs r JOIN files f ON f.id = r.file_id '
      + 'WHERE f.path LIKE ''%Unit3.pas'' AND r.name_text = ''Process'' ORDER BY r.start_line';
    var Q: TDLProcResult:= S5Go(Fx, Fx.P('J'), ['sql', '--db', Fx.P('J\fx.sqlite'), '--json', '--query', Sq]);
    var Bound16: Boolean:= False;
    var Any17: Boolean:= False;
    var Bound17: Boolean:= False;
    var Rows: string:= '';
    var QJ: TJSONValue:= TJSONObject.ParseJSONValue(Q.StdOut);
    try
      var RowsArr: TJSONArray:= (if QJ is TJSONObject then TJSONObject(QJ).GetValue<TJSONArray>('rows') else nil);
      for var K: Integer:= 0 to (if RowsArr = nil then -1 else RowsArr.Count - 1) do
      begin
        var Row: TJSONValue:= RowsArr.Items[K];
        var Cells: TJSONArray:= Row as TJSONArray;
        var Ln: Integer:= (Cells.Items[0] as TJSONNumber).AsInt;
        var Sym: Integer:= (if Cells.Items[1] is TJSONNumber then (Cells.Items[1] as TJSONNumber).AsInt else 0);
        Rows:= Rows + Format('%d/%d;', [Ln, Sym]);  // dl:ok concat-in-loop@4332 -- REVIEWED 2026-12-06 DTEST4C: a few characters per cell / line of a small fixture file
        if (Ln = 16) and (Sym <> 0) then  // dl:ok magic-literal@a35d -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
          Bound16:= True;
        if Ln = 17 then  // dl:ok large-magic-number@35ab, magic-literal@35ab -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        begin
          Any17:= True;
          if Sym <> 0 then
            Bound17:= True;
        end;
      end;
    finally
      QJ.Free;
    end;
    FRec.Add(IDS[0], Bound16, 'rows=' + Rows);
    FRec.Add(IDS[1], Any17 and not Bound17, 'rows=' + Rows);
    var R: TDLProcResult:= Ren('J', RenArgs + ['--json']);
    FRec.Add(IDS[2], R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var Got: string:= EditSet(R.StdOut);
    FRec.Add(IDS[3], Got = EXPECTED, 'got=' + Got);
    FRec.Add(IDS[4], S5Cx(R.Both, 'drag-lint: note: .*Unit3\.pas:17:\d+: refused \[receiver-untyped\]: unresolved reference to "Process" not renamed'), 'out=' + R.Both);
    // A
    NewFx('A', True);
    var H2: TBytes:= TFile.ReadAllBytes(Fx.P('A\src\Unit2.pas'));
    R:= Ren('A', RenArgs + ['--apply', '--no-backup']);
    FRec.Add(IDS[5], (R.ExitCode = 2) and S5Cx(R.Both, 'refused \[receiver-untyped\]'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    var U3: string:= Fx.Text('A\src\Unit3.pas');
    FRec.Add(IDS[6], S5Cx(U3, '  A\.Process;'#13#10), '');
    FRec.Add(IDS[7], S5Cx(U3, '  ExtThing\.Process;'#13#10), '');
    FRec.Add(IDS[8], C4SameBytes(TFile.ReadAllBytes(Fx.P('A\src\Unit2.pas')), H2), '');
    // P
    NewFx('P', False);
    R:= Ren('P', RenArgs + ['--json']);
    Got:= EditSet(R.StdOut);
    FRec.Add(IDS[9], Got = EXPECTED, 'got=' + Got);
    FRec.Add(IDS[10], S5Cx(R.Both, 'refused \[receiver-untyped\]: unresolved reference'), 'out=' + R.Both);
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameUnresolvedByNameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameUnresolvedByNameTest.T1UnresolvedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnresolvedCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameUnresolvedByNameTest);

end.
