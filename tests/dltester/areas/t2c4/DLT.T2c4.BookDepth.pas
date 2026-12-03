unit DLT.T2c4.BookDepth;

/// <summary>The `#depth N` book directive and the tree-depth precedence of proptree / convert-scaffold: --depth N beats the
/// book's `#depth N` (read via --rules), which beats the default 5; convert-validate reports a bad `#depth` as a `line N:`
/// error; --print-parsed lists it; convert-validate / convert-apply ignore the value; bad --depth values and files exit 2.</summary>
/// <remarks>Twin of tests\autotest\run_convert_book_depth.ps1 (45 checks -> 45 tests, same expectations; the 7-class chain
/// fixture is written fresh into a scratch folder, proptree reads stdout only as the runner does). The runs happen once, in
/// order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_book_depth.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4BookDepthTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes and indexes the fixture and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure BookDepthCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.T2a1;

const
  MSG = '#depth must be an integer 1..10';

/// <summary>Source of the straight class chain TDeep.L1: TL1, TL1.L2: TL2 ... TL6.L7: TL7, each with a leaf V.</summary>
function DeepFixSource: string;
begin
  Result:= 'unit DeepFix;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10 +
    '  TL7 = class(TPersistent)'#10'  private'#10'    FV: Integer;'#10'  published'#10'    property V: Integer read FV write FV;'#10'  end;'#10#10;
  for var K: Integer:= 6 downto 1 do  // dl:ok magic-literal@b8fd -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    Result:= Result + Format('  TL%d = class(TPersistent)'#10'  private'#10'    FL%d: TL%d;'#10'    FV: Integer;'#10'  published'#10 +  // dl:ok concat-in-loop@a23b -- REVIEWED 2026-12-03 DTEST2c: builds the diagnostic text of a few lines for a failing Check, n is tiny
      '    property L%d: TL%d read FL%d write FL%d;'#10'    property V: Integer read FV write FV;'#10'  end;'#10#10, [K, K + 1, K + 1, K + 1, K + 1, K + 1, K + 1]);
  Result:= Result.Replace('FL7: TL7;', 'FL7: TL7;');
  Result:= Result +
    '  TDeep = class(TComponent)'#10'  private'#10'    FL1: TL1;'#10'  published'#10'    property L1: TL1 read FL1 write FL1;'#10'  end;'#10#10 +
    '  TDeep2 = class(TComponent)'#10'  private'#10'    FL1: TL1;'#10'  published'#10'    property L1: TL1 read FL1 write FL1;'#10'  end;'#10#10 +
    'implementation'#10#10'end.'#10;
end;

/// <summary>Number of dot-separated segments of a path.</summary>
function Segs(const pPath: string): Integer;
begin
  Result:= Length(pPath.Split(['.']));
end;

procedure TDLT2c4BookDepthTest.SetupFixture;  // dl:ok cyclomatic-complexity@70d5 -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4bookdepth');
  try
    Fx.Put('fx\DeepFix.pas', DeepFixSource);
    Fx.Put('fx\DeepForm.pas', 'unit DeepForm;'#10#10'interface'#10#10'uses'#10'  Classes, DeepFix;'#10#10'type'#10'  TDeepForm = class(TForm)'#10'    d1: TDeep;'#10'  end;'#10#10 +
      'implementation'#10#10'{$R *.dfm}'#10#10'end.'#10);
    Fx.Put('fx\DeepForm.dfm', 'object DeepForm: TDeepForm'#10'  object d1: TDeep'#10'  end'#10'end'#10);
    var R: TC4Res:= Fx.Index(Fx.P('fx'));
    FRec.Add('fx', (R.Code = 0) and TFile.Exists(Fx.Db), R.Out);

    // proptree result: stdout only (2>$null), the property paths and the largest segment count
    var Paths: TArray<string>;
    var MaxS: Integer;
    var Pt: TFunc<TArray<string>, TC4Res>:=
      function(pA: TArray<string>): TC4Res
      begin
        Fx.OutOnly:= True;
        try
          var A: TArray<string>:= ['proptree', '--qname', 'DeepFix.TDeep', '--no-write-back', '--json', '--db', Fx.Db];
          A:= A + pA;
          Result:= Fx.Run(A);
        finally
          Fx.OutOnly:= False;
        end;
        Paths:= nil;
        MaxS:= 0;
        for var It: TJSONObject in C4Objs(Result.J, 'properties') do
        begin
          Paths:= Paths + [C4Str(It, 'path')];
          if Segs(C4Str(It, 'path')) > MaxS then
            MaxS:= Segs(C4Str(It, 'path'));
        end;
      end;
    var Has: TFunc<string, Boolean>:=
      function(pP: string): Boolean
      begin
        Result:= False;
        for var S: string in Paths do
          if SameText(S, pP) then
            Exit(True);
      end;
    var Joined: TFunc<string>:=
      function: string
      begin
        Result:= string.Join(',', Paths);
      end;
    var D2: string:= Fx.P('d2.rules');
    Fx.Put('d2.rules', '#depth 2'#10);

    // ---- a: #depth 2 via --rules
    R:= Pt(['--rules', D2]);
    FRec.Add('a1', (R.Code = 0) and (R.J <> nil), R.Out);
    FRec.Add('a2', Has('L1.L2.V') and Has('L1.L2.L3'), Joined());
    FRec.Add('a3', MaxS = 3, 'max=' + IntToStr(MaxS));  // dl:ok magic-literal@0a73 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    FRec.Add('a4', (R.J <> nil) and C4IsTrue(R.J, 'truncated'), 'truncated=' + TT2a1.PathStr(R.J, 'truncated'));
    // ---- b: --depth wins over #depth
    R:= Pt(['--rules', D2, '--depth', '3']);
    FRec.Add('b1', (R.Code = 0) and Has('L1.L2.L3.V'), Joined());
    FRec.Add('b2', MaxS = 4, 'max=' + IntToStr(MaxS));  // dl:ok magic-literal@d0a4 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    // ---- c: default 5
    R:= Pt([]);
    FRec.Add('c1', (R.Code = 0) and Has('L1.L2.L3.L4.L5.L6'), Joined());
    FRec.Add('c2', MaxS = 6, 'max=' + IntToStr(MaxS));  // dl:ok magic-literal@a1fc -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    FRec.Add('c3', (R.J <> nil) and C4IsTrue(R.J, 'truncated'));
    R:= Pt(['--depth', '6']);
    FRec.Add('c4', (R.Code = 0) and Has('L1.L2.L3.L4.L5.L6.L7') and (MaxS = 7), 'max=' + IntToStr(MaxS));  // dl:ok magic-literal@951c -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    Fx.Put('nodepth.rules', '#note no depth here'#10);
    R:= Pt(['--rules', Fx.P('nodepth.rules')]);
    FRec.Add('c5', (R.Code = 0) and (MaxS = 6), 'max=' + IntToStr(MaxS));  // dl:ok magic-literal@ea4d -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant

    // ---- d: convert-validate reports a bad #depth as a line error
    Fx.Put('d11.rules', '#depth 11'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('d11.rules'), '--db', Fx.Db]);
    FRec.Add('d1', (R.Code = 1) and R.Out.Contains('line 1: ' + MSG), R.Out);
    Fx.Put('dx.rules', '#note n'#10'#depth x'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('dx.rules'), '--db', Fx.Db]);
    FRec.Add('d2', (R.Code = 1) and R.Out.Contains('line 2: ' + MSG), R.Out);
    Fx.Put('d0.rules', '#depth 0'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('d0.rules'), '--db', Fx.Db]);
    FRec.Add('d3', (R.Code = 1) and R.Out.Contains('line 1: ' + MSG), R.Out);
    Fx.Put('dtwo.rules', '#depth 2'#10'#note n'#10'#depth 3'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('dtwo.rules'), '--db', Fx.Db]);
    FRec.Add('d4', (R.Code = 1) and C4Rx(R.Out, 'line 3: duplicate #depth \(first on line 1\)') and not C4Rx(R.Out, 'line 1: '), R.Out);
    Fx.Put('d3.rules', '#depth 3'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('d3.rules'), '--db', Fx.Db]);
    FRec.Add('d5', (R.Code = 0) and C4Rx(R.Out, '(?m)^OK'), R.Out);
    Fx.Put('dbare.rules', '#depth'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('dbare.rules'), '--db', Fx.Db]);
    FRec.Add('d6', (R.Code = 1) and R.Out.Contains('line 1: ' + MSG), R.Out);

    // ---- e: --print-parsed lists #depth as a rule
    Fx.Put('pp.rules', '#note first'#10'#depth 2'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('pp.rules'), '--print-parsed', '--db', Fx.Db]);
    FRec.Add('e1', (R.Code = 0) and C4Rx(R.Out, '(?m)^line 2: depth 2\r?$'), R.Out);
    FRec.Add('e2', not C4Rx(R.Out, 'unknown directive') and C4Rx(R.Out, 'parsed 2 rule\(s\)'), R.Out);

    // ---- f: convert-scaffold honours #depth
    var Sc: TArray<string>:= ['convert-scaffold', '--from', 'DeepFix.TDeep', '--to', 'DeepFix.TDeep2', '--db', Fx.Db];
    R:= Fx.Run(Sc + ['--rules', D2]);
    FRec.Add('f1', (R.Code = 0) and R.Out.Contains('#link L1.L2.L3 <- L1.L2.L3'), R.Out);
    FRec.Add('f2', not R.Out.Contains('L1.L2.L3.'), R.Out);
    R:= Fx.Run(Sc);
    FRec.Add('f3', (R.Code = 0) and R.Out.Contains('#link L1.L2.L3.L4.L5.L6 <- L1.L2.L3.L4.L5.L6') and not R.Out.Contains('L1.L2.L3.L4.L5.L6.'), R.Out);
    R:= Fx.Run(Sc + ['--rules', D2, '--depth', '3']);
    FRec.Add('f4', (R.Code = 0) and R.Out.Contains('#link L1.L2.L3.L4 <- L1.L2.L3.L4') and not R.Out.Contains('L1.L2.L3.L4.'), R.Out);

    // ---- g: validation and conversion ignore #depth (lazy resolution)
    Fx.Put('g.rules', '#depth 1'#10'#convert DeepFix.TDeep -> DeepFix.TDeep2, DeepFix'#10'#link L1.L2.V <- L1.L2.V'#10);
    R:= Fx.Run(['convert-validate', '--rules', Fx.P('g.rules'), '--from', 'DeepFix.TDeep', '--to', 'DeepFix.TDeep2', '--db', Fx.Db]);
    FRec.Add('g1', (R.Code = 0) and C4Rx(R.Out, '(?m)^OK') and not C4Rx(R.Out, 'not found'), R.Out);
    Fx.OutOnly:= True;
    R:= Fx.Run(['convert-apply', '--unit', Fx.P('fx\DeepForm.pas'), '--rules', Fx.P('g.rules'), '--db', Fx.Db, '--format', 'json']);
    Fx.OutOnly:= False;
    FRec.Add('g2', (R.Code = 0) and (R.J <> nil) and C4IsTrue(R.J, 'ok') and not C4Rx(R.Out, 'not found'), R.Out);

    // ---- u: usage errors
    for var V: string in ['x', '0', '-1', '+3', '$A'] do
    begin
      R:= Fx.Run(['proptree', '--qname', 'DeepFix.TDeep', '--no-write-back', '--depth', V, '--db', Fx.Db]);
      FRec.Add('u1 ' + V, (R.Code = 2) and R.Out.Contains('--depth'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
      R:= Fx.Run(Sc + ['--depth', V]);
      FRec.Add('u2 ' + V, (R.Code = 2) and R.Out.Contains('--depth'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    end;
    R:= Fx.Run(['proptree', '--qname', 'DeepFix.TDeep', '--no-write-back', '--rules', Fx.P('no-such.rules'), '--db', Fx.Db]);
    FRec.Add('u3', (R.Code = 2) and C4Rx(R.Out, 'rules file not found'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['proptree', '--qname', 'DeepFix.TDeep', '--no-write-back', '--rules', Fx.P('d11.rules'), '--db', Fx.Db]);
    FRec.Add('u4', (R.Code = 2) and R.Out.Contains('line 1: ' + MSG), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(Sc + ['--rules', Fx.P('dtwo.rules')]);
    FRec.Add('u5', (R.Code = 2) and C4Rx(R.Out, 'line 3: duplicate #depth'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= Fx.Run(['proptree', '--qname', 'DeepFix.TDeep', '--no-write-back', '--bogus-flag', '--db', Fx.Db]);
    FRec.Add('u6', R.Code = 3, 'exit=' + IntToStr(R.Code));  // dl:ok magic-literal@0b77 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4BookDepthTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4BookDepthTest.BookDepthCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BookDepthCheck', ['fx', 'a1', 'a2', 'a3', 'a4', 'b1', 'b2', 'c1', 'c2', 'c3', 'c4', 'c5', 'd1', 'd2', 'd3', 'd4', 'd5', 'd6',
    'e1', 'e2', 'f1', 'f2', 'f3', 'f4', 'g1', 'g2', 'u1 x', 'u2 x', 'u1 0', 'u2 0', 'u1 -1', 'u2 -1', 'u1 +3', 'u2 +3', 'u1 $A', 'u2 $A', 'u3', 'u4', 'u5', 'u6']);
  TDUnitX.RegisterTestFixture(TDLT2c4BookDepthTest);

end.