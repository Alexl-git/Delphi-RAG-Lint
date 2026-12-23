unit DLT.T4as4.Fixtures;

/// <summary>Fixture texts of the t4as4 twins (DTEST4A slice 4, 1.68), generated from the here-strings of the runners (quotes doubled, CRLF lines).</summary>
/// <remarks>One function per here-string, numbered in runner order. Pure data; no state.</remarks>

interface

type
  /// <summary>Fixture texts of the t4as4 twins.</summary>
  TT44Fix = class
  public
    /// <summary>Fixture 1 of run_uba_class_local_deref_write.ps1 (here-string at line 58; "-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaClassLocalDerefWrite1: string; static;
    /// <summary>Fixture 1 of run_uba_hazard_pins.ps1 (here-string at line 58; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaHazardPins1: string; static;
    /// <summary>Fixture 1 of run_uba_method_homonym.ps1 (here-string at line 49; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaMethodHomonym1: string; static;
    /// <summary>Fixture 2 of run_uba_method_homonym.ps1 (here-string at line 66; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaMethodHomonym2: string; static;
    /// <summary>Fixture 1 of run_uba_out_param_datacopy_shape.ps1 (here-string at line 54; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaOutParamDatacopyShape1: string; static;
    /// <summary>Fixture 2 of run_uba_out_param_datacopy_shape.ps1 (here-string at line 92; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaOutParamDatacopyShape2: string; static;
    /// <summary>Fixture 3 of run_uba_out_param_datacopy_shape.ps1 (here-string at line 137; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaOutParamDatacopyShape3: string; static;
    /// <summary>Fixture 1 of run_uba_param_modes.ps1 (here-string at line 67; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaParamModes1: string; static;
    /// <summary>Fixture 2 of run_uba_param_modes.ps1 (here-string at line 108; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaParamModes2: string; static;
    /// <summary>Fixture 1 of run_uba_witness_pairing_proven.ps1 (here-string at line 76; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UbaWitnessPairingProven1: string; static;
    /// <summary>Fixture 1 of run_used_before_assignment_arrays.ps1 (here-string at line 47; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedBeforeAssignmentArrays1: string; static;
    /// <summary>Fixture 1 of run_used_before_assignment_shadow_slots.ps1 (here-string at line 42; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedBeforeAssignmentShadowSlots1: string; static;
    /// <summary>Fixture 1 of run_used_in_render.ps1 (here-string at line 98; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedInRender1: string; static;
    /// <summary>Fixture 2 of run_used_in_render.ps1 (here-string at line 143; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedInRender2: string; static;
    /// <summary>Fixture 3 of run_used_in_render.ps1 (here-string at line 255; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedInRender3: string; static;
    /// <summary>Fixture 4 of run_used_in_render.ps1 (here-string at line 282; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedInRender4: string; static;
    /// <summary>Fixture 1 of run_used_unit_not_resolvable.ps1 (here-string at line 25; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedUnitNotResolvable1: string; static;
    /// <summary>Fixture 2 of run_used_unit_not_resolvable.ps1 (here-string at line 36; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedUnitNotResolvable2: string; static;
    /// <summary>Fixture 3 of run_used_unit_not_resolvable.ps1 (here-string at line 46; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedUnitNotResolvable3: string; static;
    /// <summary>Fixture 1 of run_used_unit_rtl_aliases.ps1 (here-string at line 28; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function UsedUnitRtlAliases1: string; static;
    /// <summary>Fixture 1 of run_v151_DOCU5_tamper_rescan.ps1 (here-string at line 40; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function V151Docu5TamperRescan1: string; static;
    /// <summary>Fixture 2 of run_v151_DOCU5_tamper_rescan.ps1 (here-string at line 62; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function V151Docu5TamperRescan2: string; static;
    /// <summary>Fixture 3 of run_v151_DOCU5_tamper_rescan.ps1 (here-string at line 80; '-quoted).</summary>
    /// <returns>The fixture text, CRLF lines.</returns>
    class function V151Docu5TamperRescan3: string; static;
  end;

implementation

uses
  DLT.T4as1.Common;

class function TT44Fix.UbaClassLocalDerefWrite1: string;
begin
  Result:= TT4.Ln([
    'unit UbaClassCases;',
    '',
    'interface',
    '',
    'type',
    '  TFoo = class',
    '  public',
    '    K: Integer;',
    '  end;',
    '',
    '  TRec = record',
    '    K: Integer;',
    '  end;',
    '',
    '  THolder = class',
    '  public',
    '    FObj: TFoo;',
    '    K: Integer;',
    '    procedure SelfAndField;',
    '  end;',
    '',
    'procedure ClassWrite;',
    'procedure ClassRead;',
    'procedure RecordWrite;',
    'procedure AssignedFirst;',
    'procedure UnknownType;',
    'procedure MaybeAssigned(B: Boolean);',
    '',
    'implementation',
    '',
    'procedure ClassWrite;',
    'var',
    '  Obj: TFoo;',
    'begin',
    '  Obj.K := 1;',
    'end;',
    '',
    'procedure ClassRead;',
    'var',
    '  ObjR: TFoo;',
    '  N: Integer;',
    'begin',
    '  N := ObjR.K;',
    '  Writeln(N);',
    'end;',
    '',
    'procedure RecordWrite;',
    'var',
    '  R: TRec;',
    'begin',
    '  R.K := 2;',
    '  Writeln(R.K);',
    'end;',
    '',
    'procedure AssignedFirst;',
    'var',
    '  ObjA: TFoo;',
    'begin',
    '  ObjA := TFoo.Create;',
    '  ObjA.K := 3;',
    '  ObjA.Free;',
    'end;',
    '',
    'procedure THolder.SelfAndField;',
    'begin',
    '  K := 4;',
    '  Self.K := 5;',
    '  FObj.K := 6;',
    'end;',
    '',
    'procedure UnknownType;',
    'var',
    '  U: TNotDeclaredAnywhere;',
    'begin',
    '  U.K := 7;',
    'end;',
    '',
    'procedure MaybeAssigned(B: Boolean);',
    'var',
    '  ObjM: TFoo;',
    'begin',
    '  if B then ObjM := TFoo.Create;',
    '  ObjM.K := 8;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaHazardPins1: string;
begin
  Result:= TT4.Ln([
    'unit uUbaHazards;',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils;',
    '',
    'type',
    '  { A METHOD whose name collides with the RTL intrinsic New, declared with a',
    '    const parameter ON PURPOSE. If the bare-name lookup consults methods, this',
    '    one answers "read", and the never-assigned local below is reported. }',
    '  TCollide = class',
    '    class procedure New(const pIn: Integer);',
    '  end;',
    '',
    'procedure IntrinsicIsNotARead;',
    'procedure IntrinsicControl;',
    'procedure BareNameMethodMustNotAnswer;',
    'procedure FreeRoutineIsConsulted;',
    'procedure FreeRoutineControl;',
    '',
    'implementation',
    '',
    'class procedure TCollide.New(const pIn: Integer);',
    'begin',
    'end;',
    '',
    '{ A free routine with a var parameter: this one MUST be consulted. }',
    'procedure Grab(var pOut: Integer);',
    'begin',
    '  pOut:= 1;',
    'end;',
    '',
    '{ Same name shape, const parameter: a read, so its argument must be reported. }',
    'procedure Peek(const pIn: Integer);',
    'begin',
    'end;',
    '',
    '{ S4: SizeOf is a compile-time type query. uHazA is never assigned and must NOT',
    '  be reported -- SizeOf does not read it. }',
    'procedure IntrinsicIsNotARead;',
    'var',
    '  uHazA: Integer;',
    '  uSize: Integer;',
    'begin',
    '  uSize:= SizeOf(uHazA);',
    '  Writeln(uSize);',
    'end;',
    '',
    '{ S4 CONTROL: the same never-assigned local in a genuine read position MUST be',
    '  reported. Without this, S4 passes for a build where the rule died. }',
    'procedure IntrinsicControl;',
    'var',
    '  uHazB: Integer;',
    '  uCopy: Integer;',
    'begin',
    '  uCopy:= uHazB;',
    '  Writeln(uCopy);',
    'end;',
    '',
    '{ S5: the RTL intrinsic New DEFINES uHazC. A method named New must not answer. }',
    'procedure BareNameMethodMustNotAnswer;',
    'var',
    '  uHazC: PInteger;',
    'begin',
    '  New(uHazC);',
    '  uHazC^:= 1;',
    '  Dispose(uHazC);',
    'end;',
    '',
    '{ S5 CONTROL a: a FREE routine with a var parameter IS consulted, so its',
    '  argument is a def and must stay silent. This is what proves the bare-name',
    '  mechanism is alive rather than switched off wholesale. }',
    'procedure FreeRoutineIsConsulted;',
    'var',
    '  uHazD: Integer;',
    'begin',
    '  Grab(uHazD);',
    '  Writeln(uHazD);',
    'end;',
    '',
    '{ S5 CONTROL b: a FREE routine with a const parameter is a READ, so a',
    '  never-assigned argument MUST be reported. }',
    'procedure FreeRoutineControl;',
    'var',
    '  uHazE: Integer;',
    'begin',
    '  Peek(uHazE);',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaMethodHomonym1: string;
begin
  Result:= TT4.Ln([
    'unit uFree;',
    'interface',
    'function Probe(const AKey: string; AMember: Integer): Integer;',
    'procedure ShowVal(const AKey: string; AValue: Integer);',
    'implementation',
    'function Probe(const AKey: string; AMember: Integer): Integer;',
    'begin',
    '  Result := Length(AKey) + AMember;',
    'end;',
    'procedure ShowVal(const AKey: string; AValue: Integer);',
    'begin',
    '  Writeln(AKey, AValue);',
    'end;',
    'end.']);
end;

class function TT44Fix.UbaMethodHomonym2: string;
begin
  Result:= TT4.Ln([
    'unit uRun;',
    'interface',
    'uses uFree;',
    'type',
    '  TRun = class',
    '  public',
    '    function Probe(const AName: string; out AInfo: Integer): Boolean;',
    '    procedure Go;',
    '    procedure Ctl;',
    '  end;',
    'implementation',
    'function TRun.Probe(const AName: string; out AInfo: Integer): Boolean;',
    'begin',
    '  AInfo := Length(AName);',
    '  Result := AInfo > 0;',
    'end;',
    'procedure TRun.Go;',
    'var',
    '  HInfo: Integer;',
    'begin',
    '  if Probe(''x'', HInfo) then',
    '    Writeln(HInfo);',
    'end;',
    'procedure TRun.Ctl;',
    'var',
    '  CtlVal: Integer;',
    'begin',
    '  ShowVal(''x'', CtlVal);',
    'end;',
    'end.']);
end;

class function TT44Fix.UbaOutParamDatacopyShape1: string;
begin
  Result:= TT4.Ln([
    'unit uOutCallee;',
    '',
    'interface',
    '',
    'uses',
    '  System.SysUtils, Winapi.Windows;',
    '',
    'function ReplaceOutputIfUnchanged(const pFile: string; const pExpected: TBytes;',
    '                        const pLines: TArray<string>; out pChanged: Boolean;',
    '                        out pErrCode: DWord; out pErr: string): Boolean;',
    '',
    'function ReplaceByValue(const pFile: string; const pExpected: TBytes;',
    '                        const pLines: TArray<string>; pChanged: Boolean;',
    '                        pErrCode: DWord; out pErr: string): Boolean;',
    '',
    'implementation',
    '',
    'function ReplaceOutputIfUnchanged(const pFile: string; const pExpected: TBytes;',
    '                        const pLines: TArray<string>; out pChanged: Boolean;',
    '                        out pErrCode: DWord; out pErr: string): Boolean;',
    'begin',
    '  Result  := False;',
    '  pChanged:= False;',
    '  pErrCode:= 0;',
    '  pErr    := '''';',
    'end;',
    '',
    'function ReplaceByValue(const pFile: string; const pExpected: TBytes;',
    '                        const pLines: TArray<string>; pChanged: Boolean;',
    '                        pErrCode: DWord; out pErr: string): Boolean;',
    'begin',
    '  Result:= pChanged and (pErrCode = 0);',
    '  pErr  := '''';',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaOutParamDatacopyShape2: string;
begin
  Result:= TT4.Ln([
    'unit uOutCaller;',
    '',
    'interface',
    '',
    'procedure RunOut(const AOut: string);',
    'procedure RunValue(const AOut: string);',
    '',
    'implementation',
    '',
    'uses',
    '  System.SysUtils, Winapi.Windows, uOutCallee;',
    '',
    'procedure RunOut(const AOut: string);',
    'var',
    '  LChanged : Boolean;',
    '  LErrCode : DWord;',
    '  LErr     : string;',
    '  LExBytes : TBytes;',
    '  LOutLines: TArray<string>;',
    'begin',
    '  LExBytes := nil;',
    '  LOutLines:= nil;',
    '  if not ReplaceOutputIfUnchanged(AOut, LExBytes, LOutLines, LChanged, LErrCode, LErr) then',
    '  begin',
    '    if LChanged then Writeln(LErrCode);',
    '  end;',
    'end;',
    '',
    'procedure RunValue(const AOut: string);',
    'var',
    '  VChanged : Boolean;',
    '  VErrCode : DWord;',
    '  VErr     : string;',
    '  VExBytes : TBytes;',
    '  VOutLines: TArray<string>;',
    'begin',
    '  VExBytes := nil;',
    '  VOutLines:= nil;',
    '  if not ReplaceByValue(AOut, VExBytes, VOutLines, VChanged, VErrCode, VErr) then',
    '    Writeln(VErr);',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaOutParamDatacopyShape3: string;
begin
  Result:= TT4.Ln([
    'program OutParams;',
    '',
    'uses',
    '  uOutCallee in ''uOutCallee.pas'',',
    '  uOutCaller in ''uOutCaller.pas'';',
    '',
    'begin',
    '  RunOut(''x'');',
    '  RunValue(''x'');',
    'end.']);
end;

class function TT44Fix.UbaParamModes1: string;
begin
  Result:= TT4.Ln([
    'unit uCallee;',
    '',
    'interface',
    '',
    'procedure FillIt(var pBuf: Integer);',
    'procedure OutIt(out pBuf: Integer);',
    'procedure ReadConst(const pBuf: Integer);',
    'procedure ReadVal(pBuf: Integer);',
    'procedure TakesPtr(pBuf: PChar);',
    '',
    'implementation',
    '',
    'procedure FillIt(var pBuf: Integer);',
    'begin',
    '  pBuf := 1;',
    'end;',
    '',
    'procedure OutIt(out pBuf: Integer);',
    'begin',
    '  pBuf := 2;',
    'end;',
    '',
    'procedure ReadConst(const pBuf: Integer);',
    'begin',
    '  if pBuf = 0 then Exit;',
    'end;',
    '',
    'procedure ReadVal(pBuf: Integer);',
    'begin',
    '  if pBuf = 0 then Exit;',
    'end;',
    '',
    'procedure TakesPtr(pBuf: PChar);',
    'begin',
    '  if pBuf = nil then Exit;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaParamModes2: string;
begin
  Result:= TT4.Ln([
    'unit uConsumer;',
    '',
    'interface',
    '',
    'procedure P;',
    '',
    'implementation',
    '',
    'uses',
    '  uCallee;',
    '',
    'procedure P;',
    'var',
    '  AVar   : array[0..7] of Integer;',
    '  AOut   : array[0..7] of Integer;',
    '  AConst : array[0..7] of Integer;',
    '  AVal   : array[0..7] of Integer;',
    '  YBare  : Integer;',
    '  YOk    : Integer;',
    '  PBuf   : array[0..7] of Char;',
    'begin',
    '  FillIt(AVar[0]);',
    '  OutIt(AOut[0]);',
    '  ReadConst(AConst[0]);',
    '  ReadVal(AVal[0]);',
    '  ReadVal(YBare);',
    '  YOk := 1;',
    '  ReadVal(YOk);',
    '  TakesPtr(PBuf);',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UbaWitnessPairingProven1: string;
begin
  Result:= TT4.Ln([
    'unit uProven;',
    '',
    'interface',
    '',
    'procedure PProven(Cond: Boolean);',
    'procedure PNoInit(Cond: Boolean);',
    'procedure PNonLiteral(Cond, Retry: Boolean);',
    'procedure PCallArg(Cond: Boolean);',
    'procedure PNested(Cond: Boolean);',
    'procedure PStraySite(Cond, Other: Boolean);',
    'procedure PVarParam(Cond: Boolean; var HaveVp: Boolean);',
    'procedure PNoWitness(Cond, Other: Boolean);',
    'procedure PDefinite;',
    '',
    'implementation',
    '',
    'procedure Fill(var B: Boolean);',
    'begin',
    '  B := True;',
    'end;',
    '',
    '{ ALL FIVE CLAUSES HOLD -> silent. }',
    'procedure PProven(Cond: Boolean);',
    'var',
    '  Xpv    : Integer;',
    '  Rpv    : Integer;',
    '  HaveXpv: Boolean;',
    'begin',
    '  Rpv := 0;',
    '  HaveXpv := False;',
    '  if Cond then',
    '  begin',
    '    Xpv     := 1;',
    '    HaveXpv := True;',
    '  end;',
    '  if HaveXpv then Rpv := Xpv;',
    '  Writeln(Rpv);',
    'end;',
    '',
    '{ CLAUSE 2 broken: the flag is never initialised, so on the else-path it is',
    '  stack garbage and can read True. -> still reported. }',
    'procedure PNoInit(Cond: Boolean);',
    'var',
    '  Xni    : Integer;',
    '  Rni    : Integer;',
    '  HaveXni: Boolean;',
    'begin',
    '  Rni := 0;',
    '  if Cond then',
    '  begin',
    '    Xni     := 1;',
    '    HaveXni := True;',
    '  end;',
    '  if HaveXni then Rni := Xni;',
    '  Writeln(Rni);',
    'end;',
    '',
    '{ CLAUSE 3 broken: a NON-LITERAL write no ":= True" site scan can see.',
    '  -> still reported. }',
    'procedure PNonLiteral(Cond, Retry: Boolean);',
    'var',
    '  Xnl    : Integer;',
    '  Rnl    : Integer;',
    '  HaveXnl: Boolean;',
    'begin',
    '  Rnl := 0;',
    '  HaveXnl := False;',
    '  if Cond then',
    '  begin',
    '    Xnl     := 1;',
    '    HaveXnl := True;',
    '  end;',
    '  HaveXnl := HaveXnl or Retry;',
    '  if HaveXnl then Rnl := Xnl;',
    '  Writeln(Rnl);',
    'end;',
    '',
    '{ CLAUSE 3, second half: the flag is passed to a call that can define it',
    '  through a var parameter. -> still reported. }',
    'procedure PCallArg(Cond: Boolean);',
    'var',
    '  Xca    : Integer;',
    '  Rca    : Integer;',
    '  HaveXca: Boolean;',
    'begin',
    '  Rca := 0;',
    '  HaveXca := False;',
    '  if Cond then',
    '  begin',
    '    Xca     := 1;',
    '    HaveXca := True;',
    '  end;',
    '  Fill(HaveXca);',
    '  if HaveXca then Rca := Xca;',
    '  Writeln(Rca);',
    'end;',
    '',
    '{ CLAUSE 4 broken: the flag is set from a NESTED routine, where "the same',
    '  block" has no meaning. -> still reported. }',
    'procedure PNested(Cond: Boolean);',
    'var',
    '  Xnd    : Integer;',
    '  Rnd    : Integer;',
    '  HaveXnd: Boolean;',
    '',
    '  procedure Inner;',
    '  begin',
    '    HaveXnd := True;',
    '  end;',
    '',
    'begin',
    '  Rnd := 0;',
    '  HaveXnd := False;',
    '  if Cond then',
    '  begin',
    '    Xnd     := 1;',
    '    HaveXnd := True;',
    '  end;',
    '  Inner;',
    '  if HaveXnd then Rnd := Xnd;',
    '  Writeln(Rnd);',
    'end;',
    '',
    '{ CLAUSE 5 broken: a SECOND ":= True" site that does not assign X sits beside a',
    '  well-formed one. -> still reported. }',
    'procedure PStraySite(Cond, Other: Boolean);',
    'var',
    '  Xss    : Integer;',
    '  Rss    : Integer;',
    '  HaveXss: Boolean;',
    'begin',
    '  Rss := 0;',
    '  HaveXss := False;',
    '  if Cond then',
    '  begin',
    '    Xss     := 1;',
    '    HaveXss := True;',
    '  end;',
    '  if Other then',
    '  begin',
    '    HaveXss := True;',
    '  end;',
    '  if HaveXss then Rss := Xss;',
    '  Writeln(Rss);',
    'end;',
    '',
    '{ CLAUSE 1 broken: the flag is a var PARAMETER, so the caller may have set it',
    '  with no assignment to X anywhere. -> still reported. }',
    'procedure PVarParam(Cond: Boolean; var HaveVp: Boolean);',
    'var',
    '  Xvp: Integer;',
    '  Rvp    : Integer;',
    'begin',
    '  Rvp := 0;',
    '  if Cond then',
    '  begin',
    '    Xvp    := 1;',
    '    HaveVp := True;',
    '  end;',
    '  if HaveVp then Rvp := Xvp;',
    '  Writeln(Rvp);',
    'end;',
    '',
    '{ POSITIVE CONTROL: no witness flag at all -- an unrelated guard. }',
    'procedure PNoWitness(Cond, Other: Boolean);',
    'var',
    '  Xnw: Integer;',
    '  Rnw    : Integer;',
    'begin',
    '  Rnw := 0;',
    '  if Cond then Xnw := 1;',
    '  if Other then Rnw := Xnw;',
    '  Writeln(Rnw);',
    'end;',
    '',
    '{ POSITIVE CONTROL: definitely unassigned -- the proof must never reach here. }',
    'procedure PDefinite;',
    'var',
    '  Xdf: Integer;',
    '  Rdf    : Integer;',
    'begin',
    '  Rdf := Xdf;',
    '  Writeln(Rdf);',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedBeforeAssignmentArrays1: string;
begin
  { FPFIX24-3 P2: an element stored earlier silences a may-read of a static array, so neither array is written
    here: the managed one stays silent (zero-initialised), the unmanaged one is a must-read and still fires. }
  Result:= TT4.Ln([
    'unit uUBA;',
    'interface',
    'procedure P(Flag: Boolean);',
    'implementation',
    'procedure P(Flag: Boolean);',
    'var',
    '  SManaged: string;',
    '  IUnmanaged: Integer;',
    '  ArrManaged: array[0..2] of string;',
    '  ArrUnmanaged: array[0..2] of Integer;',
    'begin',
    '  if Flag then',
    '  begin',
    '    SManaged := ''x'';',
    '    IUnmanaged := 1;',
    '  end;',
    '  Writeln(SManaged, IUnmanaged, ArrManaged[1], ArrUnmanaged[1]);',
    'end;',
    'end.']);
end;

class function TT44Fix.UsedBeforeAssignmentShadowSlots1: string;
begin
  Result:= TT4.Ln([
    'unit uUbaShadow;',
    '',
    'interface',
    '',
    'implementation',
    '',
    'function M1(AFlag: Boolean): string;',
    'var',
    '  Plain: string;',
    'begin',
    '  Result := Plain;',
    'end;',
    '',
    'function M2(AFlag: Boolean): string;',
    'begin',
    '  Result := '''';',
    '  if AFlag then',
    '  begin',
    '    var Why := 1;',
    '    if Why = 0 then Exit;',
    '  end;',
    '  var Why: string;',
    '  Result := Why;',
    'end;',
    '',
    'function M3(AFlag: Boolean): Integer;',
    'begin',
    '  Result := 0;',
    '  if AFlag then',
    '  begin',
    '    var Why := 1;',
    '    if Why = 0 then Exit;',
    '  end;',
    '  var Why: Integer;',
    '  Result := Why;',
    'end;',
    '',
    'function M4(AFlag: Boolean): Integer;',
    'begin',
    '  Result := 0;',
    '  if AFlag then',
    '  begin',
    '    var Why: Integer;',
    '    Result := Why;',
    '  end',
    '  else',
    '  begin',
    '    var Why: Integer := 5;',
    '    Result := Why;',
    '  end;',
    'end;',
    '',
    'function M5(AFlag: Boolean): Integer;',
    'var',
    '  X: Integer;',
    'begin',
    '  if AFlag then X := 1;',
    '  Result := X;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedInRender1: string;
begin
  Result:= TT4.Ln([
    'unit uProv;',
    '',
    'interface',
    '',
    'type',
    '  TProvider = class',
    '  private',
    '    FFlag: Boolean;',
    '    FValue: Integer;',
    '    FUnused: Integer;',
    '    function GetValue: Integer;',
    '    procedure SetValue(const pV: Integer);',
    '  public',
    '    procedure Work;',
    '    property Flag: Boolean read FFlag write FFlag;',
    '    property Value: Integer read GetValue write SetValue;',
    '    property Unused: Integer read FUnused write FUnused;',
    '  end;',
    '',
    'implementation',
    '',
    'function TProvider.GetValue: Integer;',
    'begin',
    '  Result := FValue;',
    'end;',
    '',
    'procedure TProvider.SetValue(const pV: Integer);',
    'begin',
    '  FValue := pV;',
    'end;',
    '',
    'procedure TProvider.Work;',
    'var',
    '  L: Integer;',
    'begin',
    '  Value := 5;',
    '  L := Value;',
    '  Flag := False;',
    '  if L > 0 then',
    '    L := 0;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedInRender2: string;
begin
  Result:= TT4.Ln([
    'unit uCons;',
    '',
    'interface',
    '',
    'uses uProv;',
    '',
    'type',
    '  TConsumer = class',
    '  private',
    '    FProv: TProvider;',
    '  public',
    '    procedure Go;',
    '  end;',
    '',
    'implementation',
    '',
    'procedure TConsumer.Go;',
    'var',
    '  N: Integer;',
    'begin',
    '  if FProv.Flag then',
    '    FProv.Work;',
    '  FProv.Value := 3;',
    '  N := FProv.Value;',
    '  with FProv do',
    '    Flag := True;',
    '  N := N + 1;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedInRender3: string;
begin
  Result:= TT4.Ln([
    'unit uXProv;',
    '',
    'interface',
    '',
    'type',
    '  TXProv = class',
    '  private',
    '    FFlag: Boolean;',
    '    FValue: Integer;',
    '    function GetValue: Integer;',
    '  public',
    '    property Flag: Boolean read FFlag write FFlag;',
    '    property Value: Integer read GetValue;',
    '  end;',
    '',
    'implementation',
    '',
    'function TXProv.GetValue: Integer;',
    'begin',
    '  Result := FValue;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedInRender4: string;
begin
  Result:= TT4.Ln([
    'unit uUser;',
    '',
    'interface',
    '',
    'uses uXProv;',
    '',
    'type',
    '  TUser = class',
    '  private',
    '    FP: TXProv;',
    '  public',
    '    procedure Run;',
    '  end;',
    '',
    'implementation',
    '',
    'procedure TUser.Run;',
    'var',
    '  N: Integer;',
    'begin',
    '  if FP.Flag then',
    '    FP.Flag := False;',
    '  N := FP.Value;',
    '  if N > 0 then',
    '    N := 0;',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.UsedUnitNotResolvable1: string;
begin
  Result:= TT4.Ln([
    'unit TakeJob;',
    'interface',
    'type TJob = class end;',
    'implementation',
    'end.']);
end;

class function TT44Fix.UsedUnitNotResolvable2: string;
begin
  Result:= TT4.Ln([
    'unit App.Helpers;',
    'interface',
    'implementation',
    'end.']);
end;

class function TT44Fix.UsedUnitNotResolvable3: string;
begin
  Result:= TT4.Ln([
    'unit VarInsp;',
    'interface',
    'uses',
    '  TakeJob,',
    '  ovctcmmn,',
    '  App.Helpers,',
    '  Payroll_SERVER,',
    '  System.SysUtils;',
    'type TDlg = class end;',
    'implementation',
    'end.']);
end;

class function TT44Fix.UsedUnitRtlAliases1: string;
begin
  Result:= TT4.Ln([
    'unit Legacy;',
    'interface',
    'uses',
    '  Windows, SysUtils, ActiveX, ComObj, CommCtrl, ShellAPI, WinSock, Ole2, OleAuto, Registry, NoSuchUnitXyz;',
    'implementation',
    'end.']);
end;

class function TT44Fix.V151Docu5TamperRescan1: string;
begin
  Result:= TT4.Ln([
    'unit Core;',
    '',
    'interface',
    '',
    'uses SysUtils;',
    '',
    'type',
    '  EAlpha = class(Exception);',
    '',
    'procedure Alpha(const A: Integer);',
    '',
    'implementation',
    '',
    'procedure Alpha(const A: Integer);',
    'begin',
    '  if A > 0 then',
    '    raise EAlpha.Create(''alpha'');',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.V151Docu5TamperRescan2: string;
begin
  Result:= TT4.Ln([
    'unit App;',
    '',
    'interface',
    '',
    'procedure UseAlpha(const A: Integer);',
    '',
    'implementation',
    '',
    'uses Core;',
    '',
    'procedure UseAlpha(const A: Integer);',
    'begin',
    '  Alpha(A);',
    'end;',
    '',
    'end.']);
end;

class function TT44Fix.V151Docu5TamperRescan3: string;
begin
  Result:= TT4.Ln([
    'program Fx;',
    '',
    'uses',
    '  Core in ''Core.pas'',',
    '  App in ''App.pas'';',
    '',
    'begin',
    'end.']);
end;


end.
