unit DLT.T4bs4.CliD01D02InfoIndex;

/// <summary>Twin of run_v1511_CLI_d01_d02_info_index.ps1: info text prints extractor / resolver / grammar-DLL identity equal to info --json (D01); index prints parse-errors=N on its Done line, 0 for a clean tree and 1 for a broken file (D02).</summary>
/// <remarks>Same 6 checks as the runner (one test per Check line). Fixture tests\fixtures\t2-library-root-150 (top-level files) and a broken unit written in the scratch folder. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CLI_d01_d02_info_index.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4CliD01D02InfoIndexTest = class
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
    procedure T1CliD01D02InfoIndexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;


procedure TDLT4bs4CliD01D02InfoIndexTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4d01');
  try
    TT4s.CopyTop(Fx, 'tests\fixtures\t2-library-root-150', 'src');
    var Db: string:= Fx.P('p.sqlite');
    var O1: string:= TT3.Go(Fx, ['index', '--project', Fx.P('src\T2Lib.dpr'), '--db', Db]).Both;
    FRec.Add('D02: index --project Done line carries parse-errors=0', TT4s.Rx(O1, '(?m)^Done\. Files: \d+,.*parse-errors=0\b'), O1);
    Fx.Put('brk\uBroken.pas', 'unit uBroken;'#10#10'interface'#10#10'implementation'#10#10'procedure X;'#10'begin'#10'  if then begin ) ;'#10'end;'#10#10'end.'#10);
    var O2: string:= TT3.Go(Fx, ['index', Fx.P('brk'), '--db', Fx.P('b.sqlite')]).Both;
    FRec.Add('D02: index <dir> Done line counts the broken file (parse-errors=1)', TT4s.Rx(O2, '(?m)^Done\. Files: \d+,.*parse-errors=1\b'), O2);
    var Ext: string:= '';
    var Res: string:= '';
    var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['info', '--json']).StdOut);
    try
      if J <> nil then
      begin
        Ext:= J.GetValue<string>('extractor_version', '');
        Res:= J.GetValue<string>('resolver_version', '');
      end;
    finally
      J.Free;
    end;
    var T: string:= TT3.Go(Fx, ['info', '--db', Db]).Both;
    FRec.Add('D01: info text prints the extractor version (= info --json)', (Ext <> '') and TT4s.Rx(T, '(?m)^extractor: ' + TRegEx.Escape(Ext) + '\b'), T);
    FRec.Add('D01: info text prints the resolver version (= info --json)', (Res <> '') and TT4s.Rx(T, '(?m)^resolver: ' + TRegEx.Escape(Res) + '\b'), T);
    FRec.Add('D01: info text prints the grammar DLL identity', TT4s.Rx(T, '(?m)^grammar dlls: tree-sitter\.dll=\d+:[0-9A-Fa-f]{16};tree-sitter-delphi13\.dll=\d+:[0-9A-Fa-f]{16};tree-sitter-dfm\.dll='), T);
    FRec.Add('D01: the ABI line is still labelled as an ABI', TT4s.Rx(T, 'ABI, NOT a grammar version'), T);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4CliD01D02InfoIndexTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4CliD01D02InfoIndexTest.T1CliD01D02InfoIndexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CliD01D02InfoIndexCheck', ['D02: index --project Done line carries parse-errors=0',
    'D02: index <dir> Done line counts the broken file (parse-errors=1)',
    'D01: info text prints the extractor version (= info --json)',
    'D01: info text prints the resolver version (= info --json)',
    'D01: info text prints the grammar DLL identity',
    'D01: the ABI line is still labelled as an ABI']);
  TDUnitX.RegisterTestFixture(TDLT4bs4CliD01D02InfoIndexTest);

end.