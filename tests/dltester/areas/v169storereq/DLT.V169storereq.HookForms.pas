unit DLT.V169storereq.HookForms;

/// <summary>1.69 lane STORE-REQ: forms-csv algorithm v12 climbs procedure-variable hooks. Fixture
/// tests\fixtures\v169\store-req-forms: frmHkMain.btnEditClick -> THkPlan.EditForm calls HkEditHook(Self);
/// uHk.Editors binds `uHk.Plan.HkEditHook:= ShowHkEditor` once (a `:= nil` reset in finalization does not
/// count) and ShowHkEditor creates TfrmHkEd -- PROVED through the hook. HkViewHook is bound in uHk.Editors
/// AND uHk.Other -- frmHkVw stays UNPROVED, "hook uHk.Plan.HkViewHook assigned 2 times".</summary>
/// <remarks>Needs the R4 resolver fix too: the hook binding is unit-qualified, so without it the
/// indirect_edges row the walk climbs does not exist. Spawned engine on a scratch copy; no real DB.
/// Category v169storereq.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>forms-csv v12 hook-hop checks.</summary>
  [TestFixture]
  [Category('v169storereq')]
  TDLV169StoreReqHookFormsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and runs forms-csv once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HookFormsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common;

const
  COL_PROOF  = 'Launch proof';
  COL_PATH   = 'Proved launch path';
  COL_REASON = 'Unproved reason';
  C_FOOTER   = 'footer says forms-csv algorithm v12';
  C_ED       = 'frmHkEd is PROVED through the hook';
  C_ED_PATH  = 'frmHkEd path names the handler, the hook and its sole assignment';
  C_VW       = 'frmHkVw is UNPROVED';
  C_VW_WHY   = 'frmHkVw reason: hook assigned 2 times, both sites';

procedure TDLV169StoreReqHookFormsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169storereqhook');
  try
    var Dir: string:= TT4s7.PrepFixture(Fx, 'tests\fixtures\v169\store-req-forms', 'fx', '');
    var Db: string:= TT4fDb.Guard(Fx.P('hook.sqlite'));
    var Out: string:= Fx.P('hook.csv');
    TT3.Go(Fx, ['index', Dir, '--db', Db, '--library-db', 'none']);
    var Fc: TDLProcResult:= TT3.Go(Fx, ['forms-csv', '--project', Dir + '\HookForms.dproj', '--db', Db, '--output', Out]);
    var Csv: TT7Csv:= TT7Csv.Create(if TFile.Exists(Out) then TFile.ReadAllText(Out, TEncoding.UTF8) else '');
    try
      FRec.Add(C_FOOTER, ContainsText(Csv.Footer, '# forms-csv algorithm v12 |'), Csv.Footer + ' / ' + Fc.StdErr);
      FRec.Add(C_ED, Csv.CellIs('frmHkEd', COL_PROOF, 'PROVED'), '[' + Csv.Got('frmHkEd', COL_PROOF) + '] ' + Csv.Got('frmHkEd', COL_REASON));
      var Path: string:= Csv.Got('frmHkEd', COL_PATH);
      FRec.Add(C_ED_PATH, ContainsText(Path, 'TfrmHkMain.btnEditClick') and ContainsText(Path, 'via hook uHk.Plan.HkEditHook') and
        ContainsText(Path, 'sole assignment of uHk.Plan.HkEditHook: ShowHkEditor at uHk.Editors.pas:35'), Path);
      FRec.Add(C_VW, Csv.CellIs('frmHkVw', COL_PROOF, 'UNPROVED'), '[' + Csv.Got('frmHkVw', COL_PROOF) + ']');
      var Why: string:= Csv.Got('frmHkVw', COL_REASON);
      FRec.Add(C_VW_WHY, ContainsText(Why, 'hook hop') and ContainsText(Why, 'hook uHk.Plan.HkViewHook assigned 2 times') and
        ContainsText(Why, 'uHk.Editors.pas:36') and ContainsText(Why, 'uHk.Other.pas:16'), Why);
    finally
      Csv.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV169StoreReqHookFormsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV169StoreReqHookFormsTest.T1HookFormsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HookFormsCheck', [C_FOOTER, C_ED, C_ED_PATH, C_VW, C_VW_WHY]);
  TDUnitX.RegisterTestFixture(TDLV169StoreReqHookFormsTest);

end.
