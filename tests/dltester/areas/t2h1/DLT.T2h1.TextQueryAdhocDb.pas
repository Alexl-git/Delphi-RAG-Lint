unit DLT.T2h1.TextQueryAdhocDb;

/// <summary>A database built by an ad-hoc `index <dir> --db <f>` supports `query --text` exactly like a manifest-built one: the schema lists an FTS / text table, the distinctive phrase is found (exit 0), and the negative control holds: a phrase that appears nowhere reports no hit and exits 1, so a match-everything bug cannot pass.</summary>
/// <remarks>Twin of tests\autotest\run_text_query_adhoc_db.ps1 (5 tests, same expectations). The phrase is deliberately unlike anything in any other index. Engine runs are in-process. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_text_query_adhoc_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TextQueryAdhocDbTest = class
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
    procedure H1TextQueryAdhocDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2h1.Common;

procedure TDLT2h1TextQueryAdhocDbTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htxtadhoc');
  try
    Fx.Put('src\uTextAdhoc.pas', 'unit uTextAdhoc;'#10#10'interface'#10#10'resourcestring'#10'  SRefusal = ''Quokka manifold refused the ledger'';'#10#10 +
      'procedure Explode;'#10#10'implementation'#10#10'uses System.SysUtils;'#10#10'procedure Explode;'#10'begin'#10 +
      '  raise Exception.Create(''Quokka manifold refused the ledger, code 7'');'#10'end;'#10#10'end.'#10);
    var Db: string:= Fx.P('adhoc.sqlite');
    var Idx: TC4Res:= Fx.Index(Fx.P('src'), Db);
    var Schema: TC4Res:= Fx.Run(['schema', '--db', Db]);
    FRec.Add('schema', C4Rx(Schema.Out, 'text_index|fts'), 'schema lists no FTS / text table (index exit=' + IntToStr(Idx.Code) + '): ' + Schema.Out);
    var Hit: TC4Res:= Fx.Run(['query', '--text', 'Quokka manifold refused the ledger', '--substring', '--db', Db]);
    FRec.Add('phrase_found', C4Rx(Hit.Out, 'uTextAdhoc\.pas'), 'the distinctive phrase was not found: ' + Hit.Out);
    FRec.Add('hit_exit', Hit.Code = 0, 'a hit exited ' + IntToStr(Hit.Code));
    var Miss: TC4Res:= Fx.Run(['query', '--text', 'Zzyzx nonexistent phrase Qqq', '--substring', '--db', Db]);
    FRec.Add('control_no_hit', not C4Rx(Miss.Out, 'uTextAdhoc\.pas'), 'a nonsense phrase matched uTextAdhoc.pas: the text index matches everything: ' + Miss.Out);
    FRec.Add('control_exit', Miss.Code = 1, 'zero hits exited ' + IntToStr(Miss.Code) + ', expected 1');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TextQueryAdhocDbTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TextQueryAdhocDbTest.H1TextQueryAdhocDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TextQueryAdhocDbCheck', ['schema', 'phrase_found', 'hit_exit', 'control_no_hit', 'control_exit']);
  TDUnitX.RegisterTestFixture(TDLT2h1TextQueryAdhocDbTest);

end.
