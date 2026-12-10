unit DLT.T4cs5.RenameSameNameHandlers;

/// <summary>Twin of run_rename_same_name_handlers.ps1 (X-25): renaming Unit1.TForm1.Button1Click must not touch another form's same-named handler. --json lists exactly Unit1.pas decl and impl header, Unit1.dfm binding and the inherited Unit3.dfm binding (J); the dry run names only those files and writes nothing (D); --apply rewrites the owner and the inherited form and leaves Unit2 (unrelated) and Unit4 (redeclares the handler) byte-identical (A); a UTF-8-with-BOM unit and an LF .dfm keep their stored encoding and line ends (U, F8).</summary>
/// <remarks>30 runner checks -> 30 tests, 1:1. Spawned engine, stdout and stderr merged for the plain checks as the runner's 2>&1, the --json document read from stdout alone; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_same_name_handlers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameSameNameHandlersTest = class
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
    procedure T1SameNameCheck(const pId: string);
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
  IDS: array[0..29] of string = ('J index exits 0', 'json exits 0', 'json edit set is exact', 'json has no Unit2 edit', 'json has no Unit4 edit',
    'D index exits 0', 'dry run exits 0', 'dry run names Unit1.dfm', 'dry run names Unit3.dfm', 'dry run does not name Unit2', 'dry run does not name Unit4',
    'dry run writes nothing', 'A index exits 0', 'apply exits 0', 'Unit2.pas byte-identical', 'Unit2.dfm byte-identical', 'Unit4.pas byte-identical',
    'Unit4.dfm byte-identical', 'Unit1.pas decl renamed', 'Unit1.pas impl renamed', 'Unit1.dfm binding rewritten', 'Unit3.dfm binding rewritten',
    'Unit3.pas byte-identical', 'U index exits 0', 'U apply exits 0', 'U Unit1.pas keeps its UTF-8 BOM', 'U Unit1.pas non-ASCII comment intact',
    'U Unit1.pas renamed', 'U Unit1.dfm binding rewritten', 'U Unit1.dfm still LF-only');
  NAMES: array[0..7] of string = ('Unit1.pas', 'Unit1.dfm', 'Unit2.pas', 'Unit2.dfm', 'Unit3.pas', 'Unit3.dfm', 'Unit4.pas', 'Unit4.dfm');

function Sources(const pName: string): string;  // dl:ok too-many-exit-points@c7c6 -- REVIEWED 2026-12-06 DTEST4C: a lookup of eight fixture file texts by name, one literal per branch transcribed 1:1 from the runner file table
begin
  if pName = 'Unit1.pas' then
    Exit('''
      unit Unit1;

      interface

      uses
        Classes;

      type
        TForm1 = class(TComponent)
        published
          procedure Button1Click(Sender: TObject);
        end;

      implementation

      procedure TForm1.Button1Click(Sender: TObject);
      begin
      end;

      end.
      ''');
  if pName = 'Unit1.dfm' then
    Exit('''
      object Form1: TForm1
        object Button1: TButton
          OnClick = Button1Click
        end
      end
      ''');
  if pName = 'Unit2.pas' then
    Exit('''
      unit Unit2;

      interface

      uses
        Classes;

      type
        TForm2 = class(TComponent)
        published
          procedure Button1Click(Sender: TObject);
          procedure Other;
        end;

      implementation

      procedure TForm2.Button1Click(Sender: TObject);
      begin
      end;

      procedure TForm2.Other;
      begin
        Button1Click(nil);
      end;

      end.
      ''');
  if pName = 'Unit2.dfm' then
    Exit('''
      object Form2: TForm2
        object Button1: TButton
          OnClick = Button1Click
        end
      end
      ''');
  if pName = 'Unit3.pas' then
    Exit('''
      unit Unit3;

      interface

      uses
        Classes, Unit1;

      type
        TForm3 = class(TForm1)
        end;

      implementation

      end.
      ''');
  if pName = 'Unit3.dfm' then
    Exit('''
      inherited Form3: TForm3
        object Button9: TButton
          OnClick = Button1Click
        end
      end
      ''');
  if pName = 'Unit4.pas' then
    Exit('''
      unit Unit4;

      interface

      uses
        Classes, Unit1;

      type
        TForm4 = class(TForm1)
        published
          procedure Button1Click(Sender: TObject);
        end;

      implementation

      procedure TForm4.Button1Click(Sender: TObject);
      begin
      end;

      end.
      ''');
  Result:= '''
    inherited Form4: TForm4
      object Button8: TButton
        OnClick = Button1Click
      end
    end
    ''';
end;

function EditSet(const pStdOut: string): string;
begin
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pStdOut);
  try
    var L: TList<string>:= TList<string>.Create;
    try
      if J is TJSONArray then
        for var E: TJSONValue in TJSONArray(J) do
          L.Add(Format('%s:%d', [ExtractFileName(C4Str(E, 'file').Replace('/', '\')), C4Int(E, 'line')]));
      L.Sort(TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareText(pA, pB);
        end));
      Result:= string.Join(',', L.ToArray);
    finally
      L.Free;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4cs5RenameSameNameHandlersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5samename');
  try
    var Ren: TFunc<string, TArray<string>, TDLProcResult>:= function(pTag: string; pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['rename'];
        A:= A + pArgs + ['--db', Fx.P(pTag + '\idx.sqlite'), '--library-db', 'none'];
        Result:= S5Go(Fx, Fx.P(pTag), A);
      end;
    var NewFx: TProc<string, string>:= procedure(pTag: string; pLabel: string)
      begin
        for var N: string in NAMES do
          Fx.Put(pTag + '\src\' + N, Sources(N));
        var Ix: TDLProcResult:= S5Go(Fx, Fx.P(pTag), ['index', Fx.P(pTag + '\src'), '--db', Fx.P(pTag + '\idx.sqlite')]);
        FRec.Add(pLabel + ' index exits 0', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
      end;
    var Hash: TFunc<string, string, TBytes>:= function(pTag: string; pLeaf: string): TBytes
      begin
        Result:= TFile.ReadAllBytes(Fx.P(pTag + '\src\' + pLeaf));
      end;
    var RenArgs: TArray<string>:= ['--kind', 'symbol', '--name', 'Unit1.TForm1.Button1Click', '--to', 'OkClick'];
    var Expected: string:= 'Unit1.dfm:3,Unit1.pas:11,Unit1.pas:16,Unit3.dfm:3';
    // J
    NewFx('J', 'J');
    var R: TDLProcResult:= Ren('J', RenArgs + ['--json']);
    FRec.Add('json exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    var Got: string:= EditSet(R.StdOut);
    FRec.Add('json edit set is exact', Got = Expected, 'got=' + Got);
    FRec.Add('json has no Unit2 edit', not C4Rx(Got, '(^|,)Unit2\.'), Got);
    FRec.Add('json has no Unit4 edit', not C4Rx(Got, '(^|,)Unit4\.'), Got);
    // D
    NewFx('D', 'D');
    var Before: TDictionary<string, TBytes>:= TDictionary<string, TBytes>.Create;
    try
      for var N: string in NAMES do
        Before.Add(N, Hash('D', N));
      R:= Ren('D', RenArgs);
      FRec.Add('dry run exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
      FRec.Add('dry run names Unit1.dfm', C4Rx(R.Both, 'Unit1\.dfm'), R.Both);
      FRec.Add('dry run names Unit3.dfm', C4Rx(R.Both, 'Unit3\.dfm'), R.Both);
      FRec.Add('dry run does not name Unit2', not C4Rx(R.Both, 'Unit2\.'), R.Both);
      FRec.Add('dry run does not name Unit4', not C4Rx(R.Both, 'Unit4\.'), R.Both);
      var Same: Boolean:= True;
      for var N: string in NAMES do
        if not C4SameBytes(Hash('D', N), Before[N]) then
          Same:= False;
      FRec.Add('dry run writes nothing', Same, '');
    finally
      Before.Free;
    end;
    // A
    NewFx('A', 'A');
    var B2: TDictionary<string, TBytes>:= TDictionary<string, TBytes>.Create;
    try
      for var N: string in NAMES do
        B2.Add(N, Hash('A', N));
      R:= Ren('A', RenArgs + ['--apply', '--no-backup']);
      FRec.Add('apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
      for var K: string in ['Unit2.pas', 'Unit2.dfm', 'Unit4.pas', 'Unit4.dfm'] do
        FRec.Add(K + ' byte-identical', C4SameBytes(Hash('A', K), B2[K]), '');
      var U1: string:= Fx.Text('A\src\Unit1.pas');
      var D1: string:= Fx.Text('A\src\Unit1.dfm');
      var D3: string:= Fx.Text('A\src\Unit3.dfm');
      FRec.Add('Unit1.pas decl renamed', S5Cx(U1, 'procedure OkClick\(Sender: TObject\);'), '');
      FRec.Add('Unit1.pas impl renamed', S5Cx(U1, 'procedure TForm1\.OkClick\(Sender: TObject\);'), '');
      FRec.Add('Unit1.dfm binding rewritten', S5Cx(D1, 'OnClick = OkClick'#13#10), '');
      FRec.Add('Unit3.dfm binding rewritten', S5Cx(D3, 'OnClick = OkClick'#13#10), '');
      FRec.Add('Unit3.pas byte-identical', C4SameBytes(Hash('A', 'Unit3.pas'), B2['Unit3.pas']), '');
    finally
      B2.Free;
    end;
    // U: a UTF-8 BOM .pas and an LF .dfm keep their stored shape
    NewFx('U', 'U');
    var Bom: TEncoding:= TUTF8Encoding.Create(True);
    try
      var Pas: string:= Fx.Text('U\src\Unit1.pas').Replace('implementation'#13#10, 'implementation'#13#10'// caf' + Char($E9) + #13#10);  // dl:ok magic-literal@8f0f -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      TFile.WriteAllBytes(Fx.P('U\src\Unit1.pas'), Bom.GetPreamble + Bom.GetBytes(Pas));
      TFile.WriteAllText(Fx.P('U\src\Unit1.dfm'), Fx.Text('U\src\Unit1.dfm').Replace(#13#10, #10), TEncoding.ASCII);
      S5Go(Fx, Fx.P('U'), ['index', Fx.P('U\src'), '--db', Fx.P('U\idx.sqlite')]);
      R:= Ren('U', RenArgs + ['--apply', '--no-backup']);
      FRec.Add('U apply exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
      var Ub: TBytes:= TFile.ReadAllBytes(Fx.P('U\src\Unit1.pas'));
      FRec.Add('U Unit1.pas keeps its UTF-8 BOM', (Length(Ub) >= 3) and (Ub[0] = $EF) and (Ub[1] = $BB) and (Ub[2] = $BF) and not ((Length(Ub) >= 6) and (Ub[3] = $EF)), '');  // dl:ok boolean-expression-complexity@c73f, magic-literal@c73f -- REVIEWED 2026-12-06 DTEST4C: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      var Ut: string:= TEncoding.UTF8.GetString(Ub, 3, Length(Ub) - 3);  // dl:ok magic-literal@d2d8 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      FRec.Add('U Unit1.pas non-ASCII comment intact', Ut.Contains('// caf' + Char($E9) + #13#10), Ut);  // dl:ok magic-literal@eb6b -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      FRec.Add('U Unit1.pas renamed', S5Cx(Ut, 'procedure TForm1\.OkClick\(Sender: TObject\);'), '');
      var Ud: string:= TFile.ReadAllText(Fx.P('U\src\Unit1.dfm'), TEncoding.ASCII);
      FRec.Add('U Unit1.dfm binding rewritten', S5Cx(Ud, 'OnClick = OkClick'#10), '');
      FRec.Add('U Unit1.dfm still LF-only', not Ud.Contains(#13), '');
    finally
      Bom.Free;
    end;
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameSameNameHandlersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameSameNameHandlersTest.T1SameNameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SameNameCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameSameNameHandlersTest);

end.
