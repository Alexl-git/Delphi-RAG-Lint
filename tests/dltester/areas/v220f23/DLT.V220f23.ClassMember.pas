unit DLT.V220f23.ClassMember;

/// <summary>move-member slice 2 (2.2 F23): a class member to another class. Golden plans for a method pull-up, a field
/// pull-up, a property pull-up and a delegated method; every refusal with its positive control; the verb (--to-class,
/// --via, --json, --preview-json, --apply with and without the compile gate) and the MCP tool.</summary>
/// <remarks>Two copies of one small project are written per run (SetupFixture): 'cm' is only planned against, 'ap' is
/// rewritten by the --apply test. The compile-gate test copies tests\fixtures\refactor\mvclass and skips without RAD
/// Studio. Every engine call is a spawned engine with `--library-db none`. Category v220f23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common,
  DLT.T4f.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.MoveMember;

type
  /// <summary>Moving a class member to another class.</summary>
  [TestFixture]
  [Category('v220f23')]
  TDLV220f23ClassMemberTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    procedure WriteProject(const pSub: string);
    function Plan(const pSymbol, pTarget: string; const pVia: string = ''): TMoveMemberPlan;
    function Code(const pSymbol, pTarget: string; const pVia: string = ''): string;
    function Verb(const pSub: string; const pExtra: array of string): TC4Res;
  public
    /// <summary>Writes and indexes the two fixture copies once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A method moves up to an indexed ancestor: its declaration (with the /// lines) goes into the ancestor
    /// under its own visibility keyword, its implementation header is requalified; callers are not edited.</summary>
    [Test] procedure PullUpMethodGolden;
    /// <summary>A field and a property move up; a property whose accessor is declared in the target plans.</summary>
    [Test] procedure PullUpFieldAndPropertyGolden;
    /// <summary>A method moves to the class of a field: the target gains the declaration and the body, the member's
    /// class keeps the method as a one-line delegate through the field.</summary>
    [Test] procedure DelegateMethodGolden;
    /// <summary>RED-first anchor: the moved text uses a member that stays (in the class, or in a class between it and
    /// the target); the same member into the class that declares what it reads plans.</summary>
    [Test] procedure RefuseSelfUse;
    /// <summary>virtual / override members and a body calling inherited refuse; a static method plans.</summary>
    [Test] procedure RefuseVirtualChain;
    /// <summary>A strict private field a staying member uses refuses; a public field plans.</summary>
    [Test] procedure RefuseVisibility;
    /// <summary>A published member, a default-visibility member of a form unit and a member a .dfm names refuse.</summary>
    [Test] procedure RefusePublishedAndDfm;
    /// <summary>A member of a generic class refuses; the same shape on a plain class plans.</summary>
    [Test] procedure RefuseGenericClass;
    /// <summary>Name clash in the target; target neither ancestor nor field type (in this unit or another); a field sent
    /// to a non-ancestor; a constructor; two fields of the target type (and the --via control).</summary>
    [Test] procedure RefuseShapeAndRelation;
    /// <summary>An edit outside the request's roots refuses (caller-outside-index); a missing member / class refuses.</summary>
    [Test] procedure RefuseOutsideRootsAndMissing;
    /// <summary>The verb: --to-class plans (exit 0), a refusal exits 2 with the code in --json, --preview-json is
    /// refactor-preview/1, usage errors exit 2.</summary>
    [Test] procedure VerbPlanRefusePreviewUsage;
    /// <summary>--apply --no-compile-gate writes the delegate; a second run on the changed file refuses (stale-file).</summary>
    [Test] procedure VerbApplyWithoutGate;
    /// <summary>--apply --project through the compile gate, both modes: exit 0 and the project builds.</summary>
    [Test] procedure VerbApplyThroughTheCompileGate;
    /// <summary>The MCP tool move_member takes to_class and answers the command line's preview files.</summary>
    [Test] procedure McpToolTakesToClass;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T4e.Dcc,
  DRagLint.Refactor.MoveClassMember,
  DRagLint.Storage.SQLite;

const
  CRLF = #13#10;
  ADDUP = 'uCm.TCmFoo.AddUp';

{ The lines joined with CRLF, plus a final CRLF. }
function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var S in pLines do
    Result:= Result + S + CRLF;
end;

procedure TDLV220f23ClassMemberTest.WriteProject(const pSub: string);
begin
  FFx.Put(pSub + '\cm.dpr', Lines(['program cm;', '', 'uses', '  uCmFar in ''uCmFar.pas'',', '  uCm in ''uCm.pas'',',
    '  uCmUser in ''uCmUser.pas'',', '  uCmForm in ''uCmForm.pas'';', '', 'begin', 'end.']));
  FFx.Put(pSub + '\uCmFar.pas', Lines(['unit uCmFar;', '', 'interface', '', 'type', '  TCmFar = class', '  public',
    '    function Far(N: Integer): Integer;', '  end;', '', 'implementation', '', 'function TCmFar.Far(N: Integer): Integer;',
    'begin', '  Result := N;', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uCm.pas', Lines([
    'unit uCm;', '', 'interface', '', 'type',                                                     // 1-5
    '  TCmHelper = class', '  public', '    function Twice(N: Integer): Integer;', '  end;', '',     // 6-10
    '  TCmBase = class', '  public', '    function Existing: Integer;', '  end;', '',                // 11-15
    '  TCmMid = class(TCmBase)', '  protected', '    FMidVal: Integer;', '  end;', '',                // 16-20
    '  TCmFoo = class(TCmMid)', '  private', '    FCount: Integer;', '    FHelper: TCmHelper;',       // 21-24
    '  strict private', '    FSecret: Integer;', '  public', '    FTagged: Integer;',                 // 25-28
    '    /// <summary>Adds A and B.</summary>', '    function AddUp(A, B: Integer): Integer;',        // 29-30
    '    function ReadsCount: Integer;', '    function ReadsMid: Integer;',                           // 31-32
    '    function ReadsSecret: Integer;', '    procedure Spin; virtual;',                             // 33-34
    '    function Existing: Integer;', '    function CallsInherited: Integer;',                       // 35-36
    '    constructor Create;', '    property Count: Integer read FCount;',                            // 37-38
    '    property Mid: Integer read FMidVal;', '  published', '    procedure Shown;', '  end;', '',   // 39-43
    '  TCmTwoHelpers = class', '  private', '    FA: TCmHelper;', '    FB: TCmHelper;', '  public',  // 44-48
    '    function Plain(N: Integer): Integer;', '  end;', '',                                         // 49-51
    '  TCmGen<T> = class', '  public', '    function Plain(N: Integer): Integer;', '  end;', '',      // 52-56
    '  TCmLone = class', '  public', '    function Plain(N: Integer): Integer;', '  end;', '',        // 57-61
    'implementation', '', 'uses', '  uCmFar;', '',                                                   // 62-66
    'function TCmHelper.Twice(N: Integer): Integer;', 'begin', '  Result := N * 2;', 'end;', '',     // 67-71
    'function TCmBase.Existing: Integer;', 'begin', '  Result := 1;', 'end;', '',                    // 72-76
    'function TCmFoo.AddUp(A, B: Integer): Integer;', 'begin', '  Result := A + B;', 'end;', '',     // 77-81
    'function TCmFoo.ReadsCount: Integer;', 'begin', '  Result := FCount;', 'end;', '',              // 82-86
    'function TCmFoo.ReadsMid: Integer;', 'begin', '  Result := FMidVal;', 'end;', '',               // 87-91
    'function TCmFoo.ReadsSecret: Integer;', 'begin', '  Result := FSecret;', 'end;', '',            // 92-96
    'procedure TCmFoo.Spin;', 'begin', 'end;', '',                                                   // 97-100
    'function TCmFoo.Existing: Integer;', 'begin', '  Result := 2;', 'end;', '',                     // 101-105
    'function TCmFoo.CallsInherited: Integer;', 'begin', '  Result := inherited Existing;', 'end;', '', // 106-110
    'constructor TCmFoo.Create;', 'begin', '  inherited Create;', '  FHelper := TCmHelper.Create;', 'end;', '', // 111-116
    'procedure TCmFoo.Shown;', 'begin', 'end;', '',                                                  // 117-120
    'function TCmTwoHelpers.Plain(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',     // 121-125
    'function TCmGen<T>.Plain(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',         // 126-130
    'function TCmLone.Plain(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',           // 131-135
    'end.']));
  FFx.Put(pSub + '\uCmUser.pas', Lines(['unit uCmUser;', '', 'interface', '', 'uses', '  uCm;', '',
    'function UseIt(F: TCmFoo): Integer;', '', 'implementation', '', 'function UseIt(F: TCmFoo): Integer;', 'begin',
    '  Result := F.AddUp(1, 2) + F.Mid;', 'end;', '', 'end.']));
  { a form unit: BtnClick has default visibility, PubClick is public and named by the .dfm }
  FFx.Put(pSub + '\uCmForm.pas', Lines(['unit uCmForm;', '', 'interface', '', 'type', '  TCmFrmBase = class', '  end;', '',
    '  TCmFrm = class(TCmFrmBase)', '    procedure BtnClick(Sender: TObject);', '  public',
    '    procedure PubClick(Sender: TObject);', '  end;', '', 'implementation', '', '{$R *.dfm}', '',
    'procedure TCmFrm.BtnClick(Sender: TObject);', 'begin', 'end;', '', 'procedure TCmFrm.PubClick(Sender: TObject);',
    'begin', 'end;', '', 'end.']));
  FFx.Put(pSub + '\uCmForm.dfm', Lines(['object CmFrm: TCmFrm', '  Left = 0', '  Top = 0', '  OnClick = BtnClick',
    '  OnDblClick = PubClick', 'end']));
  var Ix:= FFx.IndexProj(FFx.P(pSub + '\cm.dpr'), FFx.P(pSub + '.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project ' + pSub + ': ' + Ix.Out);
end;

procedure TDLV220f23ClassMemberTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220f23');
  WriteProject('cm');
  WriteProject('ap');
  FStore:= TSQLiteSymbolStore.Create(FFx.P('cm.sqlite'), True);
end;

procedure TDLV220f23ClassMemberTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

function TDLV220f23ClassMemberTest.Plan(const pSymbol, pTarget, pVia: string): TMoveMemberPlan;
begin
  var Req:= Default(TMoveClassMemberRequest);
  Req.Symbol:= pSymbol;
  Req.TargetClass:= pTarget;
  Req.Via:= pVia;
  Result:= PlanMoveClassMember(FStore, Req);
end;

function TDLV220f23ClassMemberTest.Code(const pSymbol, pTarget, pVia: string): string;
begin
  var P:= Plan(pSymbol, pTarget, pVia);
  Result:= MoveMemberRefusalCode(P.Refusal);
  if P.Refused then Result:= Result + ' (' + P.Reason + ')';
end;

function TDLV220f23ClassMemberTest.Verb(const pSub: string; const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['move-member', '--db', FFx.P(pSub + '.sqlite'), '--library-db', 'none'];
  for var A in pExtra do
    Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

{ The code alone, for an exact compare. }
function CodeOnly(const pCode: string): string;
begin
  Result:= pCode;
  var P:= Pos(' (', Result);
  if P > 0 then SetLength(Result, P - 1);
end;

procedure TDLV220f23ClassMemberTest.PullUpMethodGolden;
begin
  var P:= Plan(ADDUP, 'TCmBase');
  Assert.AreEqual(Lines(['move-member uCm.TCmFoo.AddUp -> class TCmBase', 'kind: method', 'mode: pull-up',
    'insert uCm.pas:after 13 "  public\n    /// <summary>Adds A and B.</summary>\n    function AddUp(A, B: Integer): Integer;"',
    'delete uCm.pas:29-30',
    'replace uCm.pas:77-77 "function TCmBase.AddUp(A, B: Integer): Integer;"']).TrimRight, RenderMoveMemberPlan(P));
  { the qualified target names the same class }
  Assert.AreEqual('none', Code(ADDUP, 'uCm.TCmBase'));
end;

procedure TDLV220f23ClassMemberTest.PullUpFieldAndPropertyGolden;
begin
  Assert.AreEqual(Lines(['move-member uCm.TCmFoo.FTagged -> class TCmBase', 'kind: field', 'mode: pull-up',
    'insert uCm.pas:after 13 "  public\n    FTagged: Integer;"', 'delete uCm.pas:28-28']).TrimRight,
    RenderMoveMemberPlan(Plan('uCm.TCmFoo.FTagged', 'TCmBase')));
  Assert.AreEqual(Lines(['move-member uCm.TCmFoo.Mid -> class TCmMid', 'kind: property', 'mode: pull-up',
    'insert uCm.pas:after 18 "  public\n    property Mid: Integer read FMidVal;"', 'delete uCm.pas:39-39']).TrimRight,
    RenderMoveMemberPlan(Plan('uCm.TCmFoo.Mid', 'TCmMid')));
end;

procedure TDLV220f23ClassMemberTest.DelegateMethodGolden;
begin
  var P:= Plan(ADDUP, 'TCmHelper');
  Assert.AreEqual(Lines(['move-member uCm.TCmFoo.AddUp -> class TCmHelper', 'kind: method', 'mode: delegate',
    'insert uCm.pas:after 8 "  public\n    /// <summary>Adds A and B.</summary>\n    function AddUp(A, B: Integer): Integer;"',
    'replace uCm.pas:78-80 "begin\n  Result := FHelper.AddUp(A, B);\nend;\n\nfunction TCmHelper.AddUp(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;"']).TrimRight,
    RenderMoveMemberPlan(P));
  Assert.AreEqual('none', Code(ADDUP, 'TCmHelper', 'FHelper'), 'naming the only field with --via plans the same');
end;

procedure TDLV220f23ClassMemberTest.RefuseSelfUse;
begin
  Assert.AreEqual('self-use', CodeOnly(Code('uCm.TCmFoo.ReadsCount', 'TCmBase')), 'reads FCount, which stays');
  Assert.AreEqual('self-use', CodeOnly(Code('uCm.TCmFoo.ReadsMid', 'TCmBase')), 'reads FMidVal of TCmMid, between');
  Assert.AreEqual('self-use', CodeOnly(Code('uCm.TCmFoo.ReadsCount', 'TCmHelper')), 'a delegated body cannot read FCount');
  Assert.AreEqual('self-use', CodeOnly(Code('uCm.TCmFoo.Count', 'TCmBase')), 'the property reads FCount, which stays');
  Assert.Contains(Code('uCm.TCmFoo.ReadsCount', 'TCmBase'), 'FCount');
  { positive controls }
  Assert.AreEqual('none', Code('uCm.TCmFoo.ReadsMid', 'TCmMid'), 'FMidVal is declared in TCmMid');
  Assert.AreEqual('none', Code(ADDUP, 'TCmBase'));
end;

procedure TDLV220f23ClassMemberTest.RefuseVirtualChain;
begin
  Assert.AreEqual('virtual-chain', CodeOnly(Code('uCm.TCmFoo.Spin', 'TCmBase')));
  Assert.AreEqual('virtual-chain', CodeOnly(Code('uCm.TCmFoo.Spin', 'TCmHelper')));
  Assert.AreEqual('virtual-chain', CodeOnly(Code('uCm.TCmFoo.CallsInherited', 'TCmMid')), 'inherited changes meaning');
  Assert.AreEqual('none', Code(ADDUP, 'TCmMid'), 'control: a static method plans');
end;

procedure TDLV220f23ClassMemberTest.RefuseVisibility;
begin
  Assert.AreEqual('visibility', CodeOnly(Code('uCm.TCmFoo.FSecret', 'TCmBase')), 'strict private, ReadsSecret stays');
  Assert.Contains(Code('uCm.TCmFoo.FSecret', 'TCmBase'), 'ReadsSecret', 'the reason names the staying user');
  Assert.AreEqual('none', Code('uCm.TCmFoo.FTagged', 'TCmBase'), 'control: a public field plans');
end;

procedure TDLV220f23ClassMemberTest.RefusePublishedAndDfm;
begin
  Assert.AreEqual('published', CodeOnly(Code('uCm.TCmFoo.Shown', 'TCmBase')));
  Assert.AreEqual('published', CodeOnly(Code('uCmForm.TCmFrm.BtnClick', 'TCmFrmBase')), 'default visibility in a form unit');
  Assert.AreEqual('dfm-reference', CodeOnly(Code('uCmForm.TCmFrm.PubClick', 'TCmFrmBase')), 'OnDblClick = PubClick');
  Assert.AreEqual('none', Code('uCm.TCmFoo.FTagged', 'TCmBase'), 'control: a public field of a plain unit');
end;

procedure TDLV220f23ClassMemberTest.RefuseGenericClass;
begin
  Assert.AreEqual('generic-class', CodeOnly(Code('uCm.TCmGen.Plain', 'TCmLone')));
  Assert.AreEqual('generic-class', CodeOnly(Code('uCm.TCmLone.Plain', 'TCmGen')), 'a generic target refuses too');
  Assert.AreEqual('none', Code('uCm.TCmTwoHelpers.Plain', 'TCmHelper', 'FB'), 'control: the same shape, plain classes');
end;

procedure TDLV220f23ClassMemberTest.RefuseShapeAndRelation;
begin
  Assert.AreEqual('name-clash', CodeOnly(Code('uCm.TCmFoo.Existing', 'TCmBase')));
  Assert.AreEqual('not-related', CodeOnly(Code(ADDUP, 'TCmLone')));
  Assert.AreEqual('not-related', CodeOnly(Code(ADDUP, 'TCmFar')), 'another unit, neither ancestor nor field type (F23C)');
  Assert.AreEqual('unsupported-member', CodeOnly(Code('uCm.TCmFoo.FTagged', 'TCmHelper')), 'a field cannot delegate');
  Assert.AreEqual('unsupported-member', CodeOnly(Code('uCm.TCmFoo.Create', 'TCmBase')));
  Assert.AreEqual('ambiguous-via', CodeOnly(Code('uCm.TCmTwoHelpers.Plain', 'TCmHelper')), 'FA and FB');
  Assert.AreEqual('ambiguous-via', CodeOnly(Code('uCm.TCmTwoHelpers.Plain', 'TCmHelper', 'FZ')), 'no such field');
  Assert.AreEqual('none', Code('uCm.TCmTwoHelpers.Plain', 'TCmHelper', 'FA'));
end;

procedure TDLV220f23ClassMemberTest.RefuseOutsideRootsAndMissing;
begin
  var Req:= Default(TMoveClassMemberRequest);
  Req.Symbol:= ADDUP;
  Req.TargetClass:= 'TCmBase';
  Req.Roots:= [FFx.P('elsewhere')];
  Assert.AreEqual('caller-outside-index', MoveMemberRefusalCode(PlanMoveClassMember(FStore, Req).Refusal));
  Req.Roots:= [FFx.P('cm')];
  Assert.AreEqual('none', MoveMemberRefusalCode(PlanMoveClassMember(FStore, Req).Refusal), 'control: inside the roots');
  Assert.AreEqual('no-target', CodeOnly(Code('uCm.TCmFoo.Nope', 'TCmBase')));
  Assert.AreEqual('no-target-class', CodeOnly(Code(ADDUP, 'TCmNope')));
  Assert.AreEqual('not-class-member', CodeOnly(Code('uCmFar.TCmFar', 'TCmBase')), 'a class is not a member');
end;

procedure TDLV220f23ClassMemberTest.VerbPlanRefusePreviewUsage;
begin
  var R:= Verb('cm', ['--name', ADDUP, '--to-class', 'TCmBase', '--plan']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.Contains(R.Out, 'mode: pull-up');
  var J:= Verb('cm', ['--name', 'uCm.TCmFoo.ReadsCount', '--to-class', 'TCmBase', '--plan', '--json']);
  Assert.AreEqual(2, J.Code, J.Out);
  Assert.AreEqual('self-use', J.J.GetValue<string>('refused.code'));
  Assert.AreEqual('TCmBase', J.J.GetValue<string>('target_class'));
  var Pv:= Verb('cm', ['--name', ADDUP, '--to-class', 'TCmHelper', '--preview-json']);
  Assert.AreEqual(0, Pv.Code, Pv.Out);
  Assert.AreEqual('refactor-preview/1', Pv.J.GetValue<string>('schema'));
  Assert.AreEqual(1, Pv.J.GetValue<TJSONArray>('files').Count, 'only uCm.pas changes');
  Assert.Contains(Pv.J.GetValue<string>('apply_cmd'), '--to-class');
  Assert.AreEqual(2, Verb('cm', ['--name', ADDUP, '--to-class', 'TCmBase', '--to-unit', 'uCmFar', '--plan']).Code, 'both targets');
  Assert.AreEqual(2, Verb('cm', ['--name', ADDUP, '--to-unit', 'uCmFar', '--via', 'FHelper', '--plan']).Code, '--via needs --to-class');
  Assert.AreEqual(2, Verb('cm', ['--name', ADDUP, '--plan']).Code, 'no target');
end;

procedure TDLV220f23ClassMemberTest.VerbApplyWithoutGate;
begin
  var R:= Verb('ap', ['--name', ADDUP, '--to-class', 'TCmHelper', '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(0, R.Code, R.Out);
  var U:= TFile.ReadAllText(FFx.P('ap\uCm.pas'));
  Assert.Contains(U, '  Result := FHelper.AddUp(A, B);' + CRLF);
  Assert.Contains(U, 'function TCmHelper.AddUp(A, B: Integer): Integer;' + CRLF + 'begin' + CRLF + '  Result := A + B;');
  Assert.Contains(U, 'function TCmFoo.AddUp(A, B: Integer): Integer;', 'the delegate stays');
  Assert.Contains(TFile.ReadAllText(FFx.P('ap\uCmUser.pas')), 'F.AddUp(1, 2)', 'callers are not edited');
  var Again:= Verb('ap', ['--name', ADDUP, '--to-class', 'TCmBase', '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(2, Again.Code, Again.Out);
  Assert.Contains(Again.Out, 'stale-file');
  Assert.AreEqual(U, TFile.ReadAllText(FFx.P('ap\uCm.pas')), 'the refused run wrote nothing');
end;

procedure TDLV220f23ClassMemberTest.VerbApplyThroughTheCompileGate;
begin
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
  for var Mode in ['TCmBase', 'TCmHelper'] do
  begin
    var Sub:= 'g' + Mode;
    FFx.CopyFixture('tests\fixtures\refactor\mvclass', Sub);
    var Ix:= FFx.IndexProj(FFx.P(Sub + '\CmDemo.dproj'), FFx.P(Sub + '.sqlite'), ['--library-db', 'none']);
    Assert.AreEqual(0, Ix.Code, Ix.Out);
    var Run: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['move-member', '--name', 'CmLib.TCmFoo.AddUp',
      '--to-class', Mode, '--apply', '--project', FFx.P(Sub + '\CmDemo.dproj'), '--rsvars', T4E_RSVARS, '--db',
      FFx.P(Sub + '.sqlite'), '--library-db', 'none'], FFx.Work);
    Assert.AreEqual(0, Run.ExitCode, Mode + ': ' + Run.Both);
    Assert.Contains(Run.Both, 'the project builds');
    Assert.Contains(TFile.ReadAllText(FFx.P(Sub + '\CmLib.pas')), 'function ' + Mode + '.AddUp(A, B: Integer): Integer;');
    Assert.IsTrue(TT4eDcc.BuildOk(TT4eDcc.MsBuild(FFx.P(Sub + '\CmDemo.dproj'), 'Debug', 'Win64').Both, ['BUILD_EXITCODE=0'],
      'error [EF]\d+'), Mode + ': the moved project builds on its own');
  end;
end;

procedure TDLV220f23ClassMemberTest.McpToolTakesToClass;
const
  R_INIT = 1;
  R_PLAN = 2;
begin
  var Sess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P('cm.sqlite'),
    [TT4fRpc.Msg(R_INIT, 'initialize', '{}'),
     TT4fRpc.Msg(R_PLAN, 'tools/call', '{"name":"move_member","arguments":{"name":"uCm.TCmFoo.AddUp","to_class":"TCmHelper"}}')], []);
  try
    var Content:= TJSONObject(Sess.ResultOf(R_PLAN)).GetValue<TJSONArray>('content');
    var Doc:= TJSONObject.ParseJSONValue(Content.Items[0].GetValue<string>('text', ''));
    try
      Assert.IsNotNull(Doc, 'the tool answers a JSON document');
      var Cli:= Verb('cm', ['--name', ADDUP, '--to-class', 'TCmHelper', '--preview-json']);
      Assert.AreEqual(Cli.J.GetValue<TJSONArray>('files').ToJSON, Doc.GetValue<TJSONArray>('files').ToJSON,
        'the tool returns the files of the command line''s preview');
    finally
      Doc.Free;
    end;
  finally
    Sess.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220f23ClassMemberTest);

end.
