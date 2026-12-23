unit DLT.V250isnotguard25.Rules;

/// <summary>ISNOTGUARD25 (2.5, rule FP): unsafe-typecast-without-is honours the early-exit guard 'if X is not T then Exit;'. Each check lints one small fixture unit and counts the rule's findings. The five fixed false positives (guard then Exit / raise / begin..Exit end / Continue in a loop, cast nested deeper than the guard) must report 0; the five positive controls (guard on another variable, guard on another type, then-branch that falls through, assignment to X between guard and cast, guard in a sibling block that does not enclose the cast) must still report 1.</summary>
/// <remarks>Every engine call is spawned on a scratch fixture; the engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it, so the same area runs RED on the base engine and GREEN on the fixed one). Category v250isnotguard25. The flat file-wide 'X is T' guard set suppresses by variable and type for the whole file, so every case is its own unit.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250isnotguard25')]
  TDLV250IsNotGuard25Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250IsNotGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  RULE = 'unsafe-typecast-without-is';
  CRLF = #13#10;
  IdFixExit    = 'fix1 if Sender is not TButton then Exit; then TButton(Sender): no finding';
  IdFixRaise   = 'fix2 guard with then raise: no finding';
  IdFixBlock   = 'fix3 guard with then begin Beep; Exit; end: no finding';
  IdFixLoop    = 'fix4 guard with then Continue on an inline var in a for loop: no finding';
  IdFixNested  = 'fix5 cast nested in a later if block after the guard: no finding';
  IdTpOtherVar = 'tp1 POSITIVE CONTROL: guard on another variable still fires';
  IdTpOtherTyp = 'tp2 POSITIVE CONTROL: guard on another type still fires';
  IdTpFallThru = 'tp3 POSITIVE CONTROL: guard whose then-branch falls through still fires';
  IdTpAssigned = 'tp4 POSITIVE CONTROL: assignment to X between guard and cast still fires';
  IdTpSibling  = 'tp5 POSITIVE CONTROL: guard in a sibling block that does not enclose the cast still fires';

function Unit1(const pBody: string): string;
begin
  Result:= 'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF
    + 'procedure P(Sender: TObject; O: TObject; B: Boolean);' + CRLF + 'begin' + CRLF + pBody + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

function CountHits(pFx: TC4Fx; const pName, pText: string): Integer;
begin
  pFx.Put(pName, pText);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint', pFx.P(pName), '--enable', RULE], pFx.Work).Both;
  Result:= TRegEx.Matches(Out1, '\[\w+\]\s+' + RULE + ':').Count;
end;

procedure TDLV250IsNotGuard25Test.SetupFixture;
  procedure Check(pFx: TC4Fx; const pId, pName, pBody: string; pWant: Integer);
  begin
    var N: Integer:= CountHits(pFx, pName, Unit1(pBody));
    FRec.Add(pId, N = pWant, 'hits=' + IntToStr(N) + ' want=' + IntToStr(pWant));
  end;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250-isnotguard');
  try
    Check(Fx, IdFixExit, 'fix1.pas', '  if Sender is not TButton then Exit;' + CRLF + '  TButton(Sender).Caption := ''a'';', 0);
    Check(Fx, IdFixRaise, 'fix2.pas', '  if Sender is not TButton then raise Exception.Create(''x'');' + CRLF + '  TButton(Sender).Caption := ''a'';', 0);
    Check(Fx, IdFixBlock, 'fix3.pas', '  if Sender is not TButton then begin Beep; Exit; end;' + CRLF + '  TButton(Sender).Caption := ''a'';', 0);
    Check(Fx, IdFixLoop, 'fix4.pas', '  for var K := 0 to 3 do' + CRLF + '  begin' + CRLF + '    var X: TObject := O;' + CRLF + '    if X is not TButton then Continue;' + CRLF + '    TButton(X).Caption := ''a'';' + CRLF + '  end;', 0);
    Check(Fx, IdFixNested, 'fix5.pas', '  if Sender is not TButton then Exit;' + CRLF + '  if B then' + CRLF + '  begin' + CRLF + '    Beep;' + CRLF + '    TButton(Sender).Caption := ''a'';' + CRLF + '  end;', 0);

    Check(Fx, IdTpOtherVar, 'tp1.pas', '  if O is not TButton then Exit;' + CRLF + '  TButton(Sender).Caption := ''a'';', 1);
    Check(Fx, IdTpOtherTyp, 'tp2.pas', '  if Sender is not TEdit then Exit;' + CRLF + '  TButton(Sender).Caption := ''a'';', 1);
    Check(Fx, IdTpFallThru, 'tp3.pas', '  if Sender is not TButton then Beep;' + CRLF + '  TButton(Sender).Caption := ''a'';', 1);
    Check(Fx, IdTpAssigned, 'tp4.pas', '  if Sender is not TButton then Exit;' + CRLF + '  Sender := O;' + CRLF + '  TButton(Sender).Caption := ''a'';', 1);
    Check(Fx, IdTpSibling, 'tp5.pas', '  if B then' + CRLF + '  begin' + CRLF + '    if Sender is not TButton then Exit;' + CRLF + '    Beep;' + CRLF + '  end;' + CRLF + '  TButton(Sender).Caption := ''a'';', 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLV250IsNotGuard25Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250IsNotGuard25Test.V250IsNotGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250IsNotGuardCheck', [IdFixExit, IdFixRaise, IdFixBlock, IdFixLoop, IdFixNested, IdTpOtherVar, IdTpOtherTyp, IdTpFallThru, IdTpAssigned, IdTpSibling]);
  TDUnitX.RegisterTestFixture(TDLV250IsNotGuard25Test);
end.
