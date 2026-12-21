unit DLT.V220f23c.CrossUnit;

/// <summary>move-member slice 3 (2.2 F23C): a class member to a class of ANOTHER unit. Golden plans for a pull-up and a
/// delegate across units, the uses entries the target unit gains (interface for the declaration, implementation for
/// the body), the interface cycle they may close, what the target unit cannot see, the visibility of a member that
/// leaves its unit (refused, or widened to public with --widen-visibility), and --apply with and without the compile
/// gate.</summary>
/// <remarks>Three copies of one small project are written per run (SetupFixture): 'xc' is only planned against, 'ap'
/// is rewritten by the --apply test, 'st' has its target unit changed after the index (stale-file). The compile-gate
/// test copies tests\fixtures\refactor\mvxunit and skips without RAD Studio. Every engine call is a spawned engine with
/// `--library-db none`. Category v220f23c.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T4e7.Common,
  DLT.T4f.Common,
  DRagLint.Core.Interfaces,
  DRagLint.Refactor.MoveMember;

type
  /// <summary>Moving a class member to a class of another unit.</summary>
  [TestFixture]
  [Category('v220f23c')]
  TDLV220f23cCrossUnitTest = class
  strict private
    FFx: TT4e7Fx;
    FStore: ISymbolStore;
    procedure WriteProject(const pSub: string);
    function Plan(const pSymbol, pTarget: string; pWiden: Boolean = False): TMoveMemberPlan;
    function Code(const pSymbol, pTarget: string; pWiden: Boolean = False): string;
    function Verb(const pSub: string; const pExtra: array of string): TC4Res;
  public
    /// <summary>Writes and indexes the three fixture copies once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Releases the store and deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A method moves up to an ancestor in another unit: the declaration goes into the ancestor, the body
    /// leaves the member's unit and goes into the ancestor's implementation with its header requalified.</summary>
    [Test] procedure PullUpAcrossUnitsGolden;
    /// <summary>A method moves to the class of a field declared in another unit: that unit gains the declaration and
    /// the body; the member's class keeps a one-line delegate.</summary>
    [Test] procedure DelegateAcrossUnitsGolden;
    /// <summary>A type the moved declaration names becomes an interface uses entry of the target unit (a new uses
    /// clause there); a routine only the body calls becomes an implementation entry.</summary>
    [Test] procedure TargetGainsInterfaceAndImplementationUses;
    /// <summary>The body names a type of the member's own unit: the target unit gains it in its implementation uses,
    /// which closes no interface cycle (delegate golden; pull-up the same).</summary>
    [Test] procedure ImplementationUsesWhereEnough;
    /// <summary>The declaration names a type of the member's own unit: the interface entry it needs closes a cycle
    /// (E2047) and refuses uses-cycle with the chain; the body-only control plans.</summary>
    [Test] procedure RefuseUsesCycle;
    /// <summary>The body calls a routine of the member's implementation section, or reads a private field of another
    /// class of that unit: not-visible; a routine of another unit's interface plans.</summary>
    [Test] procedure RefuseNotVisible;
    /// <summary>A private member a staying method calls, a protected member a unit routine calls and a strict private
    /// field a staying method reads refuse visibility; --widen-visibility plans them public and says so; a protected
    /// member used only by methods of the class, and a delegate (the class keeps the member), plan unwidened.</summary>
    [Test] procedure RefuseVisibilityOrWiden;
    /// <summary>A target class in the implementation section of another unit refuses cross-unit; a name the target
    /// already declares refuses name-clash across units too.</summary>
    [Test] procedure RefuseUnreachableTargetAndClash;
    /// <summary>The verb: --widen-visibility plans (exit 0, "visibility" in --json), without it exit 2; the flag needs
    /// --to-class; --preview-json lists both files; a target unit changed since the index refuses stale-file.</summary>
    [Test] procedure VerbWidenPreviewAndStaleTarget;
    /// <summary>--apply --no-compile-gate writes both units of a pull-up; callers are not edited.</summary>
    [Test] procedure VerbApplyAcrossUnitsWithoutGate;
    /// <summary>--apply --project through the compile gate, pull-up and delegate across units with an implementation
    /// uses entry added: exit 0 and the project builds.</summary>
    [Test] procedure VerbApplyAcrossUnitsThroughTheCompileGate;
    /// <summary>The MCP tool move_member takes widen_visibility and answers the command line's preview files.</summary>
    [Test] procedure McpToolTakesWidenVisibility;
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
  ADDUP = 'uXFoo.TXFoo.AddUp';

{ The lines joined with CRLF, plus a final CRLF. }
function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var S in pLines do
    Result:= Result + S + CRLF;
end;

procedure TDLV220f23cCrossUnitTest.WriteProject(const pSub: string);
begin
  FFx.Put(pSub + '\xc.dpr', Lines(['program xc;', '', 'uses', '  uXKind in ''uXKind.pas'',', '  uXBase in ''uXBase.pas'',',
    '  uXHelp in ''uXHelp.pas'',', '  uXFoo in ''uXFoo.pas'',', '  uXUser in ''uXUser.pas'';', '', 'begin', 'end.']));
  FFx.Put(pSub + '\uXKind.pas', Lines(['unit uXKind;', '', 'interface', '', 'type', '  TXKind = (xkA, xkB);', '',
    'function Bump(N: Integer): Integer;', '', 'implementation', '', 'function Bump(N: Integer): Integer;', 'begin',
    '  Result := N + 1;', 'end;', '', 'end.']));
  { no uses clause at all: the plan writes new ones }
  FFx.Put(pSub + '\uXBase.pas', Lines([
    'unit uXBase;', '', 'interface', '', 'type', '  TXBase = class', '  public', '    function Existing: Integer;', // 1-8
    '  end;', '', 'implementation', '', 'function TXBase.Existing: Integer;', 'begin', '  Result := 1;', 'end;', '', // 9-17
    'end.']));                                                                                                       // 18
  { an interface uses clause, an initialization section, and a class only its own implementation sees }
  FFx.Put(pSub + '\uXHelp.pas', Lines([
    'unit uXHelp;', '', 'interface', '', 'uses', '  uXKind;', '', 'type', '  TXHelp = class', '  public',         // 1-10
    '    function Twice(N: Integer): Integer;', '  end;', '', 'implementation', '',                               // 11-15
    'type', '  TXHidden = class', '  public', '    function Hid: Integer;', '  end;', '',                          // 16-21
    'function TXHidden.Hid: Integer;', 'begin', '  Result := 0;', 'end;', '',                                      // 22-26
    'function TXHelp.Twice(N: Integer): Integer;', 'begin', '  Result := N * 2;', 'end;', '',                      // 27-31
    'initialization', 'end.']));                                                                                   // 32-33
  FFx.Put(pSub + '\uXFoo.pas', Lines([
    'unit uXFoo;', '', 'interface', '', 'uses', '  uXKind, uXBase, uXHelp;', '', 'type',                          // 1-8
    '  TXLocal = record', '    V: Integer;', '  end;', '', '  TXOther = class', '  private', '    FHid: Integer;',  // 9-15
    '  end;', '', '  TXFoo = class(TXBase)', '  private', '    FHelp: TXHelp;',                                   // 16-20
    '    function PrivCalc(N: Integer): Integer;', '  strict private', '    FSecret: Integer;', '  protected',       // 21-24
    '    function ProtCalc(N: Integer): Integer;', '    function ProtOut(N: Integer): Integer;', '  public',         // 25-27
    '    /// <summary>Adds A and B.</summary>', '    function AddUp(A, B: Integer): Integer;',                     // 28-29
    '    function UsesKind(K: TXKind): Integer;', '    function UsesBump(N: Integer): Integer;',                     // 30-31
    '    function UsesLocalBody(N: Integer): Integer;', '    function UsesLocalDecl(R: TXLocal): Integer;',          // 32-33
    '    function UsesHidden(N: Integer): Integer;', '    function ReadsOther(N: Integer): Integer;',                // 34-35
    '    function CallsPriv: Integer;', '    function CallsProt: Integer;', '    function ReadsSecret: Integer;',    // 36-38
    '    function Existing: Integer;', '    function ToHidden: Integer;', '  end;', '',                            // 39-42
    'var', '  GOther: TXOther;', '', 'implementation', '',                                                         // 43-47
    'function Hidden(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',                                // 48-52
    'function TXFoo.PrivCalc(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',                        // 53-57
    'function TXFoo.ProtCalc(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',                        // 58-62
    'function TXFoo.ProtOut(N: Integer): Integer;', 'begin', '  Result := N;', 'end;', '',                         // 63-67
    'function Peek(F: TXFoo): Integer;', 'begin', '  Result := F.ProtOut(1);', 'end;', '',                         // 68-72
    'function TXFoo.AddUp(A, B: Integer): Integer;', 'begin', '  Result := A + B;', 'end;', '',                    // 73-77
    'function TXFoo.UsesKind(K: TXKind): Integer;', 'begin', '  Result := Ord(K);', 'end;', '',                    // 78-82
    'function TXFoo.UsesBump(N: Integer): Integer;', 'begin', '  Result := Bump(N);', 'end;', '',                  // 83-87
    'function TXFoo.UsesLocalBody(N: Integer): Integer;', 'var', '  R: TXLocal;', 'begin', '  R.V := N;',          // 88-92
    '  Result := R.V;', 'end;', '',                                                                                // 93-95
    'function TXFoo.UsesLocalDecl(R: TXLocal): Integer;', 'begin', '  Result := R.V;', 'end;', '',                 // 96-100
    'function TXFoo.UsesHidden(N: Integer): Integer;', 'begin', '  Result := Hidden(N);', 'end;', '',              // 101-105
    'function TXFoo.ReadsOther(N: Integer): Integer;', 'begin', '  Result := GOther.FHid + N;', 'end;', '',        // 106-110
    'function TXFoo.CallsPriv: Integer;', 'begin', '  Result := PrivCalc(1);', 'end;', '',                         // 111-115
    'function TXFoo.CallsProt: Integer;', 'begin', '  Result := ProtCalc(1);', 'end;', '',                         // 116-120
    'function TXFoo.ReadsSecret: Integer;', 'begin', '  Result := FSecret;', 'end;', '',                           // 121-125
    'function TXFoo.Existing: Integer;', 'begin', '  Result := 2;', 'end;', '',                                    // 126-130
    'function TXFoo.ToHidden: Integer;', 'begin', '  Result := 3;', 'end;', '',                                    // 131-135
    'end.']));
  FFx.Put(pSub + '\uXUser.pas', Lines(['unit uXUser;', '', 'interface', '', 'uses', '  uXFoo;', '',
    'function UseIt(F: TXFoo): Integer;', '', 'implementation', '', 'function UseIt(F: TXFoo): Integer;', 'begin',
    '  Result := F.AddUp(1, 2);', 'end;', '', 'end.']));
  var Ix:= FFx.IndexProj(FFx.P(pSub + '\xc.dpr'), FFx.P(pSub + '.sqlite'), ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index of the fixture project ' + pSub + ': ' + Ix.Out);
end;

procedure TDLV220f23cCrossUnitTest.SetupFixture;
begin
  FFx:= TT4e7Fx.Create('v220f23c');
  WriteProject('xc');
  WriteProject('ap');
  WriteProject('st');
  FStore:= TSQLiteSymbolStore.Create(FFx.P('xc.sqlite'), True);
end;

procedure TDLV220f23cCrossUnitTest.TearDownFixture;
begin
  FStore:= nil;
  FreeAndNil(FFx);
end;

function TDLV220f23cCrossUnitTest.Plan(const pSymbol, pTarget: string; pWiden: Boolean): TMoveMemberPlan;
begin
  var Req:= Default(TMoveClassMemberRequest);
  Req.Symbol:= pSymbol;
  Req.TargetClass:= pTarget;
  Req.Widen:= pWiden;
  Result:= PlanMoveClassMember(FStore, Req);
end;

function TDLV220f23cCrossUnitTest.Code(const pSymbol, pTarget: string; pWiden: Boolean): string;
begin
  var P:= Plan(pSymbol, pTarget, pWiden);
  Result:= MoveMemberRefusalCode(P.Refusal);
  if P.Refused then Result:= Result + ' (' + P.Reason + ')';
end;

function TDLV220f23cCrossUnitTest.Verb(const pSub: string; const pExtra: array of string): TC4Res;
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

procedure TDLV220f23cCrossUnitTest.PullUpAcrossUnitsGolden;
begin
  Assert.AreEqual(Lines(['move-member uXFoo.TXFoo.AddUp -> class TXBase', 'kind: method', 'mode: pull-up',
    'insert uXBase.pas:after 8 "  public\n    /// <summary>Adds A and B.</summary>\n    function AddUp(A, B: Integer): Integer;"',
    'insert uXBase.pas:after 17 "function TXBase.AddUp(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n"',
    'delete uXFoo.pas:28-29',
    'delete uXFoo.pas:73-77']).TrimRight, RenderMoveMemberPlan(Plan(ADDUP, 'TXBase')));
  Assert.AreEqual('none', Code(ADDUP, 'uXBase.TXBase'), 'the qualified target names the same class');
end;

procedure TDLV220f23cCrossUnitTest.DelegateAcrossUnitsGolden;
begin
  Assert.AreEqual(Lines(['move-member uXFoo.TXFoo.AddUp -> class TXHelp', 'kind: method', 'mode: delegate',
    'replace uXFoo.pas:74-76 "begin\n  Result := FHelp.AddUp(A, B);\nend;"',
    'insert uXHelp.pas:after 11 "  public\n    /// <summary>Adds A and B.</summary>\n    function AddUp(A, B: Integer): Integer;"',
    'insert uXHelp.pas:after 31 "function TXHelp.AddUp(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n"']).TrimRight,
    RenderMoveMemberPlan(Plan(ADDUP, 'TXHelp')));
end;

procedure TDLV220f23cCrossUnitTest.TargetGainsInterfaceAndImplementationUses;
begin
  Assert.AreEqual(Lines(['move-member uXFoo.TXFoo.UsesKind -> class TXBase', 'kind: method', 'mode: pull-up',
    'uses: uXBase.pas interface +uXKind',
    'insert uXBase.pas:after 3 "\nuses uXKind;"',
    'insert uXBase.pas:after 8 "  public\n    function UsesKind(K: TXKind): Integer;"',
    'insert uXBase.pas:after 17 "function TXBase.UsesKind(K: TXKind): Integer;\nbegin\n  Result := Ord(K);\nend;\n"',
    'delete uXFoo.pas:30-30',
    'delete uXFoo.pas:78-82']).TrimRight, RenderMoveMemberPlan(Plan('uXFoo.TXFoo.UsesKind', 'TXBase')));
  var Bump:= RenderMoveMemberPlan(Plan('uXFoo.TXFoo.UsesBump', 'TXBase'));
  Assert.Contains(Bump, 'uses: uXBase.pas implementation +uXKind', 'only the body calls Bump');
  Assert.Contains(Bump, 'insert uXBase.pas:after 11 "\nuses uXKind;"');
  { positive control: a target unit that already has the unit in its interface gains nothing }
  Assert.DoesNotContain(RenderMoveMemberPlan(Plan('uXFoo.TXFoo.UsesKind', 'TXHelp')), 'uses:');
end;

procedure TDLV220f23cCrossUnitTest.ImplementationUsesWhereEnough;
begin
  Assert.AreEqual(Lines(['move-member uXFoo.TXFoo.UsesLocalBody -> class TXHelp', 'kind: method', 'mode: delegate',
    'uses: uXHelp.pas implementation +uXFoo',
    'replace uXFoo.pas:89-94 "begin\n  Result := FHelp.UsesLocalBody(N);\nend;"',
    'insert uXHelp.pas:after 11 "  public\n    function UsesLocalBody(N: Integer): Integer;"',
    'insert uXHelp.pas:after 14 "\nuses uXFoo;"',
    'insert uXHelp.pas:after 31 "function TXHelp.UsesLocalBody(N: Integer): Integer;\nvar\n  R: TXLocal;\nbegin\n  R.V := N;\n  Result := R.V;\nend;\n"']).TrimRight,
    RenderMoveMemberPlan(Plan('uXFoo.TXFoo.UsesLocalBody', 'TXHelp')));
  Assert.Contains(RenderMoveMemberPlan(Plan('uXFoo.TXFoo.UsesLocalBody', 'TXBase')),
    'uses: uXBase.pas implementation +uXFoo', 'pull-up: the same entry in the ancestor''s unit');
end;

procedure TDLV220f23cCrossUnitTest.RefuseUsesCycle;
begin
  var C:= Code('uXFoo.TXFoo.UsesLocalDecl', 'TXHelp');
  Assert.AreEqual('uses-cycle', CodeOnly(C), 'TXLocal in the declaration: uXHelp would need uXFoo in its interface');
  Assert.Contains(C, 'uXHelp -> uXFoo -> uXHelp', 'the reason names the chain');
  Assert.AreEqual('uses-cycle', CodeOnly(Code('uXFoo.TXFoo.UsesLocalDecl', 'TXBase')), 'pull-up: the same cycle');
  Assert.AreEqual('none', Code('uXFoo.TXFoo.UsesLocalBody', 'TXHelp'), 'control: TXLocal in the body only');
end;

procedure TDLV220f23cCrossUnitTest.RefuseNotVisible;
begin
  var H:= Code('uXFoo.TXFoo.UsesHidden', 'TXBase');
  Assert.AreEqual('not-visible', CodeOnly(H), 'Hidden is declared in the implementation section of uXFoo');
  Assert.Contains(H, 'Hidden');
  var O:= Code('uXFoo.TXFoo.ReadsOther', 'TXBase');
  Assert.AreEqual('not-visible', CodeOnly(O), 'FHid is private to TXOther, which stays in uXFoo');
  Assert.Contains(O, 'FHid');
  Assert.AreEqual('not-visible', CodeOnly(Code('uXFoo.TXFoo.UsesHidden', 'TXHelp')), 'delegate: the same');
  Assert.AreEqual('none', Code('uXFoo.TXFoo.UsesBump', 'TXBase'), 'control: Bump is in the interface of uXKind');
end;

procedure TDLV220f23cCrossUnitTest.RefuseVisibilityOrWiden;
begin
  var P:= Code('uXFoo.TXFoo.PrivCalc', 'TXBase');
  Assert.AreEqual('visibility', CodeOnly(P), 'private, and CallsPriv stays in uXFoo');
  Assert.Contains(P, '--widen-visibility', 'the reason names the flag');
  Assert.AreEqual('visibility', CodeOnly(Code('uXFoo.TXFoo.ProtOut', 'TXBase')), 'protected, and Peek is no method of a descendant');
  Assert.AreEqual('visibility', CodeOnly(Code('uXFoo.TXFoo.FSecret', 'TXBase')), 'strict private, ReadsSecret stays');
  { widened }
  var W:= RenderMoveMemberPlan(Plan('uXFoo.TXFoo.PrivCalc', 'TXBase', True));
  Assert.Contains(W, 'visibility: private -> public');
  Assert.Contains(W, 'insert uXBase.pas:after 8 "  public\n    function PrivCalc(N: Integer): Integer;"');
  Assert.AreEqual('none', Code('uXFoo.TXFoo.ProtOut', 'TXBase', True));
  Assert.Contains(RenderMoveMemberPlan(Plan('uXFoo.TXFoo.FSecret', 'TXBase', True)), 'visibility: strict private -> public');
  { positive controls }
  var Prot:= RenderMoveMemberPlan(Plan('uXFoo.TXFoo.ProtCalc', 'TXBase'));
  Assert.Contains(Prot, '"  protected\n    function ProtCalc(N: Integer): Integer;"', 'only TXFoo methods call it');
  Assert.DoesNotContain(Prot, 'visibility:');
  Assert.AreEqual('none', Code('uXFoo.TXFoo.PrivCalc', 'TXHelp'), 'a delegate: TXFoo keeps PrivCalc');
  Assert.DoesNotContain(RenderMoveMemberPlan(Plan(ADDUP, 'TXBase', True)), 'visibility:', 'public needs no widening');
end;

procedure TDLV220f23cCrossUnitTest.RefuseUnreachableTargetAndClash;
begin
  { TXHidden is declared in the implementation section of uXHelp }
  var Req:= Default(TMoveClassMemberRequest);
  Req.Symbol:= 'uXFoo.TXFoo.ToHidden';
  Req.TargetClass:= 'TXHidden';
  var R:= PlanMoveClassMember(FStore, Req);
  Assert.AreEqual('cross-unit', MoveMemberRefusalCode(R.Refusal), R.Reason);
  Assert.AreEqual('name-clash', CodeOnly(Code('uXFoo.TXFoo.Existing', 'TXBase')), 'TXBase.Existing');
  Assert.AreEqual('not-related', CodeOnly(Code(ADDUP, 'TXOther')), 'neither ancestor nor field type, same as one unit');
  Assert.AreEqual('none', Code('uXFoo.TXFoo.ToHidden', 'TXBase'), 'control: the reachable ancestor');
end;

procedure TDLV220f23cCrossUnitTest.VerbWidenPreviewAndStaleTarget;
begin
  var J:= Verb('xc', ['--name', 'uXFoo.TXFoo.PrivCalc', '--to-class', 'TXBase', '--widen-visibility', '--plan', '--json']);
  Assert.AreEqual(0, J.Code, J.Out);
  Assert.AreEqual('private -> public', J.J.GetValue<string>('visibility'));
  var N:= Verb('xc', ['--name', 'uXFoo.TXFoo.PrivCalc', '--to-class', 'TXBase', '--plan', '--json']);
  Assert.AreEqual(2, N.Code, N.Out);
  Assert.AreEqual('visibility', N.J.GetValue<string>('refused.code'));
  Assert.AreEqual(2, Verb('xc', ['--name', ADDUP, '--to-unit', 'uXKind', '--widen-visibility', '--plan']).Code,
    '--widen-visibility needs --to-class');
  var Pv:= Verb('xc', ['--name', ADDUP, '--to-class', 'TXHelp', '--preview-json']);
  Assert.AreEqual(0, Pv.Code, Pv.Out);
  Assert.AreEqual(2, Pv.J.GetValue<TJSONArray>('files').Count, 'uXFoo.pas and uXHelp.pas');
  { the target unit changes after the index; the member's unit does not }
  TFile.AppendAllText(FFx.P('st\uXHelp.pas'), '{ changed }' + CRLF);
  var St:= Verb('st', ['--name', ADDUP, '--to-class', 'TXHelp', '--plan']);
  Assert.AreEqual(2, St.Code, St.Out);
  Assert.Contains(St.Out, 'stale-file');
  Assert.Contains(St.Out, 'uXHelp.pas');
  Assert.AreEqual(0, Verb('st', ['--name', ADDUP, '--to-class', 'TXBase', '--plan']).Code, 'control: an unchanged target');
end;

procedure TDLV220f23cCrossUnitTest.VerbApplyAcrossUnitsWithoutGate;
begin
  var R:= Verb('ap', ['--name', 'uXFoo.TXFoo.UsesLocalBody', '--to-class', 'TXBase', '--apply', '--no-compile-gate',
    '--no-backup']);
  Assert.AreEqual(0, R.Code, R.Out);
  var B:= TFile.ReadAllText(FFx.P('ap\uXBase.pas'));
  Assert.Contains(B, 'implementation' + CRLF + CRLF + 'uses uXFoo;' + CRLF);
  Assert.Contains(B, '    function UsesLocalBody(N: Integer): Integer;' + CRLF + '  end;');
  Assert.Contains(B, 'function TXBase.UsesLocalBody(N: Integer): Integer;' + CRLF + 'var' + CRLF + '  R: TXLocal;');
  var F:= TFile.ReadAllText(FFx.P('ap\uXFoo.pas'));
  Assert.DoesNotContain(F, 'UsesLocalBody', 'declaration and body left the member''s unit');
  Assert.Contains(F, 'function TXFoo.UsesLocalDecl(R: TXLocal): Integer;', 'its neighbour stays');
  Assert.Contains(TFile.ReadAllText(FFx.P('ap\uXUser.pas')), 'F.AddUp(1, 2)', 'callers are not edited');
end;

procedure TDLV220f23cCrossUnitTest.VerbApplyAcrossUnitsThroughTheCompileGate;
begin
  if not TT4eDcc.Available then
    Assert.Pass('SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
  for var Mode in ['TXBase', 'TXHelp'] do
  begin
    var Sub:= 'g' + Mode;
    FFx.CopyFixture('tests\fixtures\refactor\mvxunit', Sub);
    var Ix:= FFx.IndexProj(FFx.P(Sub + '\XDemo.dproj'), FFx.P(Sub + '.sqlite'), ['--library-db', 'none']);
    Assert.AreEqual(0, Ix.Code, Ix.Out);
    var Run: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['move-member', '--name', 'XLib.TXFoo.Calc',
      '--to-class', Mode, '--apply', '--project', FFx.P(Sub + '\XDemo.dproj'), '--rsvars', T4E_RSVARS, '--db',
      FFx.P(Sub + '.sqlite'), '--library-db', 'none'], FFx.Work);
    Assert.AreEqual(0, Run.ExitCode, Mode + ': ' + Run.Both);
    Assert.Contains(Run.Both, 'the project builds');
    var Target:= TFile.ReadAllText(FFx.P(Sub + '\' + Copy(Mode, 2, MaxInt) + '.pas'));
    Assert.Contains(Target, 'function ' + Mode + '.Calc(N: Integer): Integer;', Mode + ': the body is in the target unit');
    Assert.Contains(Target, 'uses XLib;', Mode + ': the implementation entry for TXRec');
    Assert.IsTrue(TT4eDcc.BuildOk(TT4eDcc.MsBuild(FFx.P(Sub + '\XDemo.dproj'), 'Debug', 'Win64').Both, ['BUILD_EXITCODE=0'],
      'error [EF]\d+'), Mode + ': the moved project builds on its own');
  end;
end;

procedure TDLV220f23cCrossUnitTest.McpToolTakesWidenVisibility;
const
  R_INIT = 1;
  R_PLAN = 2;
begin
  var Sess:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.Work, FFx.P('xc.sqlite'),
    [TT4fRpc.Msg(R_INIT, 'initialize', '{}'),
     TT4fRpc.Msg(R_PLAN, 'tools/call', '{"name":"move_member","arguments":{"name":"uXFoo.TXFoo.PrivCalc",' +
       '"to_class":"TXBase","widen_visibility":true}}')], []);
  try
    var Content:= TJSONObject(Sess.ResultOf(R_PLAN)).GetValue<TJSONArray>('content');
    var Doc:= TJSONObject.ParseJSONValue(Content.Items[0].GetValue<string>('text', ''));
    try
      Assert.IsNotNull(Doc, 'the tool answers a JSON document');
      var Cli:= Verb('xc', ['--name', 'uXFoo.TXFoo.PrivCalc', '--to-class', 'TXBase', '--widen-visibility', '--preview-json']);
      Assert.AreEqual(2, Cli.J.GetValue<TJSONArray>('files').Count, 'control: the widened plan edits two files');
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
  TDUnitX.RegisterTestFixture(TDLV220f23cCrossUnitTest);

end.
