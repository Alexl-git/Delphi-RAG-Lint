unit DLT.V280prec28b.Rules;

/// <summary>False positives of the default rules m to z that 2.8 removes, each with the finding that must stay.</summary>
/// <remarks>Each fixture folder under tests\lint-project is indexed on its own, then lint-all runs the one rule with an empty
/// config. A line marked // HIT must carry the rule, every other line must not. Category v280prec28b.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One test per fixture unit: the finding lines are exactly the HIT lines.</summary>
  [TestFixture]
  [Category('v280prec28b')]
  TDLTV280Prec28BTest = class
  public
    /// <summary>The finding lines of a rule in a fixture unit equal its HIT lines.</summary>
    /// <param name="pRule">Rule id.</param>
    /// <param name="pFolder">Folder below tests\lint-project; a sub-folder lib is indexed first, as the library.</param>
    /// <param name="pFile">Fixture file name.</param>
    /// <param name="pHits">Expected number of HIT lines, so that an unmarked fixture cannot pass by accident.</param>
    [Test]
    [TestCase('null: a constant named Null is silent', 'null-compare,prec28b_nullcmp,uNullConst.pas,2')]
    [TestCase('raw memory: a fresh block is cleared', 'managed-type-raw-memory,prec28b_rawmem,uFreshBlock.pas,4')]
    [TestCase('ctor: no ancestor has a constructor', 'missing-inherited-ctor,prec28b_ctor,uCtors.pas,3')]
    [TestCase('object free: the finally part protects it', 'unprotected-object-free,prec28b_objfree,uObjFree.pas,4')]
    [TestCase('min max: Result is a number too', 'manual-min-max,prec28b_minmax,uMinMaxResult.pas,3')]
    [TestCase('self assignment: a property runs its setter', 'self-assignment,prec28b_selfassign,uSelfAssign.pas,3')]
    [TestCase('size: a record of a C header is no interface', 'wrong-size-memory-op,prec28b_memop,uSize.pas,2')]
    [TestCase('leak: the pointer leaves in an integer', 'raw-memory-leak,prec28b_memop,uLeak.pas,1')]
    [TestCase('dtor: no ancestor has a destructor', 'missing-inherited-dtor,prec28b_ctor,uDtors.pas,2')]
    [TestCase('message: DoExit is the default work of CM_EXIT', 'message-handler-without-inherited,prec28b_msg,uMsg.pas,2')]
    procedure HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  HIT_MARK    = '// HIT';
  LIB_DIR     = 'lib';
  SHOWN_CHARS = 300;

/// <summary>The lines of a lint-all --json answer (a bare array) that report pFile, as a sorted comma list.</summary>
function FindingLines(const pJson, pRule, pFile: string): string;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'lint-all --json parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TJSONValue in TJSONArray(Doc) do
        if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True) then
          Lines.Add(F.GetValue<Integer>('start_line', 0));
      Lines.Sort;
      var Parts: TArray<string>:= nil;
      for var L: Integer in Lines do
        Parts:= Parts + [L.ToString];
      Result:= string.Join(',', Parts);
    finally
      Lines.Free;
    end;
  finally
    Doc.Free;
  end;
end;

// positive-control: null-compare, managed-type-raw-memory, manual-min-max, message-handler-without-inherited, missing-inherited-ctor, missing-inherited-dtor, raw-memory-leak, self-assignment, unprotected-object-free, wrong-size-memory-op
procedure TDLTV280Prec28BTest.HitLinesOnly(const pRule, pFolder, pFile: string; pHits: Integer);
begin
  var Work: string:= TDLWorkDir.New('v280prec28b');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.Copy(TDLPaths.Repo('tests\lint-project\' + pFolder), Src);
    var Cfg: string:= TPath.Combine(Work, 'empty.json');
    TFile.WriteAllText(Cfg, '{}', TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'm.sqlite');
    var LibDb: string:= 'none';
    if TDirectory.Exists(TPath.Combine(Src, LIB_DIR)) then
    begin
      LibDb:= TPath.Combine(Work, 'lib.sqlite');
      var LibSrc: string:= TPath.Combine(Work, LIB_DIR);
      TDirectory.Move(TPath.Combine(Src, LIB_DIR), LibSrc);
      TDLEngine.Run(['index', LibSrc, '--db', LibDb, '--library-db', 'none'], Work);
    end;
    TDLEngine.Run(['index', Src, '--db', Db, '--library-db', LibDb], Work);
    var Json: string:= TDLEngine.Run(['lint-all', '--db', Db, '--library-db', LibDb, '--json', '--quiet', '--config', Cfg,
      '--rules-dir', TDLPaths.Repo('rules'), '--rule', pRule], Work).StdOut;
    var Want: TArray<string>:= nil;
    var Text: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Src, pFile));
    for var I: Integer:= 0 to High(Text) do
      if Text[I].Contains(HIT_MARK) then
        Want:= Want + [(I + 1).ToString];
    Assert.AreEqual(pHits, Integer(Length(Want)), 'HIT marks in the fixture');
    Assert.AreEqual(string.Join(',', Want), FindingLines(Json, pRule, pFile), pRule + ': finding lines vs HIT lines');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Prec28BTest);

end.
