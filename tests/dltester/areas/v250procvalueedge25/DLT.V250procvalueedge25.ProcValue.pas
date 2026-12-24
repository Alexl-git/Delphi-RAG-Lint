unit DLT.V250procvalueedge25.ProcValue;

/// <summary>2.5 PROCVALUEEDGE25 (resolver): a routine named where it is not called -- the whole right side of an
/// assignment to a procedural target (procedure / function type, `of object`, `reference to`, an event
/// property), `@Routine`, or a whole argument to a procedural parameter -- earns a call_edges row of kind
/// 'address', never a call. A function whose result is assigned to, or passed as, a non-procedural value stays a
/// call (dcc64 13.2 semantics, proven by running the fixture: only FnCall, FnArgCall, MethFnCall and MethFnArgCall
/// execute).</summary>
/// <remarks>One scratch fixture (fx\), written here, indexed by the engine under test into a scratch DB; each check
/// reads the call_edges row of the ref naming a routine in a file and reports 'call' (edge_kind NULL), 'address'
/// or NO_EDGE (no row, or more than one). RED on the base: member-access targets passed as a procedural argument
/// (`TakeMeth(O.MethArg)`) or assigned to a function-of-object variable (`MF:= O.MethFnVar`) were certain
/// calls. Controls: bare shapes already address on the base, the function calls, and a member function passed to an
/// overload set with a string overload beside a procedural one (dcc picks the string overload: a call). Category
/// v250procvalueedge25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Procedure-value sites: address edges, never calls; function calls stay calls.</summary>
  [TestFixture]  // dl:ok middle-man -- REVIEWED 2026-12-23 PROCVALUEEDGE25: DLTester twin house shape (TC4Rec recorder + TestCaseProvider), the fixture forwards to the recorder by design
  [Category('v250procvalueedge25')]
  TDLTV250procvalueedge25ProcValueTest = class
  strict private
    FRec: TC4Rec;
    /// <summary>Records check pId: the edge of the ref naming pName in pFile (each name is written once per fixture
    /// file) is pWant ('call' or 'address'; a missing or doubled edge fails).</summary>
    procedure Expect(pFx: TC4Fx; const pId, pFile, pName, pWant: string);
  public
    /// <summary>Writes the fixture, indexes it and reads each site's edge kind.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250procvalueedge25Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CRLF    = #13#10;
  NO_EDGE = '<no edge>';

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + CRLF;  // dl:ok concat-in-loop@cde3 -- REVIEWED 2026-12-23 PROCVALUEEDGE25: test helper joins the fixture lines once
end;

/// <summary>'call' or 'address' for the single call_edges row of the ref naming pName in pFile; NO_EDGE when there
/// is no such row or more than one.</summary>
function EdgeAt(pFx: TC4Fx; const pFile, pName: string): string;
begin
  var R: TTwinRows:= TT3.Sql(pFx, pFx.Db,
    'SELECT COALESCE(NULLIF(e.edge_kind, ''''), ''call'') AS k FROM refs r JOIN files f ON f.id = r.file_id ' +
    'JOIN call_edges e ON e.ref_id = r.id WHERE r.name_text = ''' + pName + ''' AND f.path LIKE ''%\' + pFile + '''');  // dl:ok sql-like-leading-wildcard@deb2 -- REVIEWED 2026-12-23 PROCVALUEEDGE25: a suffix match on the two-file scratch fixture DB; the temp folder prefix is not known here
  if Length(R.Rows) <> 1 then
    Exit(NO_EDGE);
  Result:= R.Rows[0][0];
end;

procedure TDLTV250procvalueedge25ProcValueTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250procvalueedge25');
  try
    Fx.Put('fx\uPvTarget.pas', Src([
      'unit uPvTarget;', '', 'interface', '', 'type', '  TPvProc = procedure;',
      '  TPvMeth = procedure of object;', '  TPvRef = reference to procedure;', '  TPvFn = function: Integer;',
      '  TPvMethFn = function: Integer of object;', '  TPvEmit = reference to procedure(const pS: string);',
      '', '  TPvObj = class', '  private', '    FOnGo: TPvMeth;', '    FOnWire: TPvMeth;', '  public',
      '    procedure MethEvent;', '    procedure MethVar;', '    procedure MethArg;',
      '    procedure MethSelfField;', '    procedure MethSelfProp;', '    function MethFnVar: Integer;',
      '    function MethFnCall: Integer;', '    procedure Wire;', '    procedure MethSelfArg;',
      '    function MethSelfFnVar: Integer;', '    function MethFnArgCall: Integer;',
      '    function MethStr: string;', '    property OnGo: TPvMeth read FOnGo write FOnGo;',
      '    property OnWire: TPvMeth read FOnWire write FOnWire;', '  end;', '', 'procedure ProcVar;',
      'procedure ProcAt;', 'procedure ProcAtPtr;', 'procedure ProcRef;', 'procedure ProcArg;',
      'procedure ProcRefArg;', 'function FnVar: Integer;', 'function FnCall: Integer;',
      'function FnArgCall: Integer;', 'procedure TakeProc(pP: TPvProc);', 'procedure TakeMeth(pM: TPvMeth);',
      'procedure TakeRef(pR: TPvRef);', 'procedure TakeInt(pI: Integer);', 'procedure TakeFn(pF: TPvFn);',
      'function FnArg: Integer;', 'procedure TakeStr(const pS: string); overload;',
      'procedure TakeStr(const pE: TPvEmit); overload;', '', 'implementation', '',
      'procedure ProcVar; begin end;', 'procedure ProcAt; begin end;', 'procedure ProcAtPtr; begin end;',
      'procedure ProcRef; begin end;', 'procedure ProcArg; begin end;', 'procedure ProcRefArg; begin end;',
      'function FnVar: Integer; begin Result:= 1; end;', 'function FnCall: Integer; begin Result:= 2; end;',
      'function FnArgCall: Integer; begin Result:= 3; end;', 'procedure TakeProc(pP: TPvProc); begin end;',
      'procedure TakeMeth(pM: TPvMeth); begin end;', 'procedure TakeRef(pR: TPvRef); begin end;',
      'procedure TakeInt(pI: Integer); begin end;', 'procedure TakeFn(pF: TPvFn); begin end;',
      'function FnArg: Integer; begin Result:= 6; end;', 'procedure TakeStr(const pS: string); begin end;',
      'procedure TakeStr(const pE: TPvEmit); begin end;',
      'function TPvObj.MethStr: string; begin Result:= ''x''; end;',
      'procedure TPvObj.MethSelfArg; begin end;',
      'function TPvObj.MethSelfFnVar: Integer; begin Result:= 7; end;',
      'function TPvObj.MethFnArgCall: Integer; begin Result:= 8; end;', '',
      'procedure TPvObj.MethEvent; begin end;', 'procedure TPvObj.MethVar; begin end;',
      'procedure TPvObj.MethArg; begin end;', 'procedure TPvObj.MethSelfField; begin end;',
      'procedure TPvObj.MethSelfProp; begin end;',
      'function TPvObj.MethFnVar: Integer; begin Result:= 4; end;',
      'function TPvObj.MethFnCall: Integer; begin Result:= 5; end;', '', 'procedure TPvObj.Wire;', 'var',
      '  MF: TPvMethFn;', 'begin', '  FOnWire:= MethSelfField;', '  OnWire:= MethSelfProp;',
      '  TakeMeth(MethSelfArg);', '  MF:= MethSelfFnVar;', '  if Assigned(MF) then TakeInt(MethFnArgCall);',
      'end;', '', 'end.']));
    Fx.Put('fx\PvProg.dpr', Src([
      'program PvProg;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  uPvTarget;', '', 'var', '  P: TPvProc;',
      '  M: TPvMeth;', '  R: TPvRef;', '  F: TPvFn;', '  MF: TPvMethFn;', '  I: Integer;', '  Q: Pointer;',
      '  O: TPvObj;', '', 'begin', '  O:= TPvObj.Create;', '  P:= ProcVar;', '  P:= @ProcAt;',
      '  Q:= @ProcAtPtr;', '  R:= ProcRef;', '  F:= FnVar;', '  I:= FnCall;', '  TakeProc(ProcArg);',
      '  TakeRef(ProcRefArg);', '  TakeInt(FnArgCall);', '  M:= O.MethVar;', '  O.OnGo:= O.MethEvent;',
      '  TakeMeth(O.MethArg);', '  MF:= O.MethFnVar;', '  I:= O.MethFnCall;', '  O.Wire;', '  TakeFn(FnArg);',
      '  TakeInt(O.MethFnArgCall);', '  TakeStr(O.MethStr);',
      '  if Assigned(P) and Assigned(M) and Assigned(R) and Assigned(F) and Assigned(MF) and (Q <> nil) then',
      '    Writeln(I);', '  O.Free;', 'end.']));
    FRec.Add('index exits 0', TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]).ExitCode = 0);
    Expect(Fx, 'proc_var_addr: P:= ProcVar is an address edge', 'PvProg.dpr', 'ProcVar', 'address');
    Expect(Fx, 'at_proc_addr: P:= @ProcAt is an address edge', 'PvProg.dpr', 'ProcAt', 'address');
    Expect(Fx, 'at_ptr_addr: Q:= @ProcAtPtr (Pointer) is an address edge', 'PvProg.dpr', 'ProcAtPtr', 'address');
    Expect(Fx, 'ref_proc_addr: reference-to var := ProcRef is an address edge', 'PvProg.dpr', 'ProcRef', 'address');
    Expect(Fx, 'fn_var_addr: function-type var := FnVar is an address edge', 'PvProg.dpr', 'FnVar', 'address');
    Expect(Fx, 'proc_arg_addr: TakeProc(ProcArg) is an address edge', 'PvProg.dpr', 'ProcArg', 'address');
    Expect(Fx, 'ref_arg_addr: TakeRef(ProcRefArg) is an address edge', 'PvProg.dpr', 'ProcRefArg', 'address');
    Expect(Fx, 'fn_arg_addr: TakeFn(FnArg) is an address edge', 'PvProg.dpr', 'FnArg', 'address');
    Expect(Fx, 'meth_var_addr: M:= O.MethVar is an address edge', 'PvProg.dpr', 'MethVar', 'address');
    Expect(Fx, 'meth_event_addr: O.OnGo:= O.MethEvent is an address edge', 'PvProg.dpr', 'MethEvent', 'address');
    Expect(Fx, 'meth_arg_addr: TakeMeth(O.MethArg) is an address edge', 'PvProg.dpr', 'MethArg', 'address');
    Expect(Fx, 'meth_fnvar_addr: MF:= O.MethFnVar (function of object var) is an address edge', 'PvProg.dpr', 'MethFnVar', 'address');
    Expect(Fx, 'self_field_addr: FOnWire:= MethSelfField is an address edge', 'uPvTarget.pas', 'MethSelfField', 'address');
    Expect(Fx, 'self_prop_addr: OnWire:= MethSelfProp is an address edge', 'uPvTarget.pas', 'MethSelfProp', 'address');
    Expect(Fx, 'self_arg_addr: TakeMeth(MethSelfArg) is an address edge', 'uPvTarget.pas', 'MethSelfArg', 'address');
    Expect(Fx, 'self_fnvar_addr: MF:= MethSelfFnVar is an address edge', 'uPvTarget.pas', 'MethSelfFnVar', 'address');
    Expect(Fx, 'fn_call_ctl: I:= FnCall stays a call', 'PvProg.dpr', 'FnCall', 'call');
    Expect(Fx, 'fn_argcall_ctl: TakeInt(FnArgCall) stays a call', 'PvProg.dpr', 'FnArgCall', 'call');
    Expect(Fx, 'meth_fncall_ctl: I:= O.MethFnCall stays a call', 'PvProg.dpr', 'MethFnCall', 'call');
    Expect(Fx, 'meth_fnargcall_ctl: TakeInt(O.MethFnArgCall) stays a call', 'PvProg.dpr', 'MethFnArgCall', 'call');
    Expect(Fx, 'self_fnargcall_ctl: TakeInt(MethFnArgCall) stays a call', 'uPvTarget.pas', 'MethFnArgCall', 'call');
    Expect(Fx, 'meth_ovl_call_ctl: TakeStr(O.MethStr) beside a string overload stays a call', 'PvProg.dpr', 'MethStr', 'call');
    Expect(Fx, 'take_call_ctl: TakeProc(ProcArg) is a call of TakeProc', 'PvProg.dpr', 'TakeProc', 'call');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250procvalueedge25ProcValueTest.Expect(pFx: TC4Fx; const pId, pFile, pName, pWant: string);
begin
  var Got: string:= EdgeAt(pFx, pFile, pName);
  FRec.Add(pId, SameText(Got, pWant), 'got=' + Got);
end;

procedure TDLTV250procvalueedge25ProcValueTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250procvalueedge25ProcValueTest.V250procvalueedge25Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250procvalueedge25Check', ['index exits 0',
    'proc_var_addr: P:= ProcVar is an address edge',
    'at_proc_addr: P:= @ProcAt is an address edge',
    'at_ptr_addr: Q:= @ProcAtPtr (Pointer) is an address edge',
    'ref_proc_addr: reference-to var := ProcRef is an address edge',
    'fn_var_addr: function-type var := FnVar is an address edge',
    'proc_arg_addr: TakeProc(ProcArg) is an address edge',
    'ref_arg_addr: TakeRef(ProcRefArg) is an address edge',
    'fn_arg_addr: TakeFn(FnArg) is an address edge',
    'meth_var_addr: M:= O.MethVar is an address edge',
    'meth_event_addr: O.OnGo:= O.MethEvent is an address edge',
    'meth_arg_addr: TakeMeth(O.MethArg) is an address edge',
    'meth_fnvar_addr: MF:= O.MethFnVar (function of object var) is an address edge',
    'self_field_addr: FOnWire:= MethSelfField is an address edge',
    'self_prop_addr: OnWire:= MethSelfProp is an address edge',
    'self_arg_addr: TakeMeth(MethSelfArg) is an address edge',
    'self_fnvar_addr: MF:= MethSelfFnVar is an address edge',
    'fn_call_ctl: I:= FnCall stays a call',
    'fn_argcall_ctl: TakeInt(FnArgCall) stays a call',
    'meth_fncall_ctl: I:= O.MethFnCall stays a call',
    'meth_fnargcall_ctl: TakeInt(O.MethFnArgCall) stays a call',
    'self_fnargcall_ctl: TakeInt(MethFnArgCall) stays a call',
    'meth_ovl_call_ctl: TakeStr(O.MethStr) beside a string overload stays a call',
    'take_call_ctl: TakeProc(ProcArg) is a call of TakeProc']);
  TDUnitX.RegisterTestFixture(TDLTV250procvalueedge25ProcValueTest);

end.