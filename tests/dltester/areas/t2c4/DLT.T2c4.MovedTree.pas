unit DLT.T2c4.MovedTree;

/// <summary>`convert-apply` on a source tree that was MOVED after it was indexed: the unit's file is resolved the way its
/// symbols were found, so the instance converts and its access site IS rewritten.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_moved_tree.ps1 (3 checks). V, M1 and M2 are real twins; M1 ages the resolver
/// stamp of a DB copy with the FireDAC SQLite (the runner uses sqlite3.dll). Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_moved_tree.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4MovedTreeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the original folder, moves the tree and runs the conversion once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per real Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure MovedTreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.T2a1;

const
  LIB_A = 'unit LibA;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TSrcA = class(TComponent)'#10'  private'#10'    FCaption: string;'#10'  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  LIB_B = 'unit LibB;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TDstB = class(TComponent)'#10'  private'#10'    FTitle: string;'#10'  published'#10 +
    '    property Title: string read FTitle write FTitle;'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  MOVED_PAS = 'unit MovedDM;'#10#10'interface'#10#10'uses'#10'  System.Classes, LibA;'#10#10'type'#10'  TMovedDM = class(TDataModule)'#10'    mbtn: TSrcA;'#10 +
    '    procedure Touch;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure TMovedDM.Touch;'#10'begin'#10'  mbtn.Caption := ''moved'';'#10'end;'#10#10'end.'#10;
  MOVED_DFM = 'object MovedDM: TMovedDM'#10'  object mbtn: TSrcA'#10'    Caption = ''m'''#10'  end'#10'end'#10;

/// <summary>Writes the aged resolver stamp (r=1.11.0-alpha) into a scratch DB copy, as the runner does with sqlite3.dll.</summary>
/// <param name="pDb">The scratch DB copy.</param>
procedure AgeResolverStamp(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('UPDATE schema_meta SET value=''r=1.11.0-alpha;schema=23'' WHERE key=''resolver_fingerprint''');
  finally
    C.Free;
  end;
end;

procedure TDLT2c4MovedTreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2c4moved');
  try
    Fx.Put('indexed\LibA.pas', LIB_A);
    Fx.Put('indexed\LibB.pas', LIB_B);
    Fx.Put('indexed\MovedDM.pas', MOVED_PAS);
    Fx.Put('indexed\MovedDM.dfm', MOVED_DFM);
    Fx.Put('mv.rules', '#convert LibA.TSrcA -> LibB.TDstB, LibB'#10'#link Title <- Caption'#10);
    var R: TC4Res:= Fx.Index(Fx.P('indexed'));
    FRec.Add('V', (R.Code = 0) and TFile.Exists(Fx.Db), R.Out);
    // move the tree: the DB keeps the old paths
    TDirectory.Copy(Fx.P('indexed'), Fx.P('moved'));
    TDirectory.Delete(Fx.P('indexed'), True);
    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Fx.Db, Old, True);
    AgeResolverStamp(Old);
    R:= Fx.Apply(Fx.P('moved\MovedDM.pas'), Fx.P('mv.rules'), ['--format', 'json'], Old);
    FRec.Add('M1', (R.Code = 1) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'refused') = 'true') and
      C4Rx(TT2a1.PathStr(R.J, 'reason'), TRegEx.Escape(Old) + ': edges were derived by resolver 1\.11\.0-alpha'), R.Out);
    R:= Fx.Apply(Fx.P('moved\MovedDM.pas'), Fx.P('mv.rules'), ['--format', 'json']);
    var Hits: Integer:= 0;
    for var S: string in C4Strs(R.J, 'access_sites') do
      if C4Rx(S, '^mbtn\.Caption -> mbtn\.Title') then
        Inc(Hits);
    FRec.Add('M2', (R.Code = 0) and (R.J <> nil) and (TT2a1.PathStr(R.J, 'ok') = 'true') and (C4Len(R.J, 'converted') = 1) and (Hits = 1) and  // dl:ok boolean-expression-complexity@1532 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
      (TT2a1.PathStr(R.J, 'access_sites_unverified') = '0'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2c4MovedTreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2c4MovedTreeTest.MovedTreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('MovedTreeCheck', ['V', 'M1', 'M2']);
  TDUnitX.RegisterTestFixture(TDLT2c4MovedTreeTest);

end.
