unit DLT.V250lookslikeclass25.Rules;

/// <summary>LOOKSLIKECLASS25 (2.5, rule FP): unsafe-typecast-without-is (1) no longer reads a routine call such as 'ThenAlwaysLeaves(G)' as a class cast just because the name has the shape T + lower-case run + capital, and (2) scopes the file's 'X is T' guard set to the enclosing routine. Each check lints one small fixture unit and counts the rule's findings. The two fixed false positives (routine call of that shape; and the cast in a routine whose only 'is' guard sits in another routine, which is a true positive that was hidden) are reported as: fix1 must report 0, fix2 must report 1. The positive controls: a plain TFoo(X) cast still fires, a component-prefixed class declared in the file (TfrmMain) still fires, an 'is' guard in the same routine still suppresses.</summary>
/// <remarks>Every engine call is spawned on a scratch fixture; the engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it, so the same area runs RED on the base engine and GREEN on the fixed one). Category v250lookslikeclass25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250lookslikeclass25')]
  TDLV250LooksLikeClass25Test = class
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
    procedure V250LooksLikeClassCheck(const pId: string);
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
  IdFixCall    = 'fix1 routine call ThenAlwaysLeaves(G) is not a class cast: no finding';
  IdFixScope   = 'fix2 guard in ANOTHER routine no longer hides the unguarded cast: 1 finding';
  IdTpPlain    = 'tp1 POSITIVE CONTROL: unguarded TButton(Sender) still fires';
  IdTpFileType = 'tp2 POSITIVE CONTROL: lower-prefixed class declared in the file (TfrmMain) still fires';
  IdTpSameProc = 'tp3 POSITIVE CONTROL: an is-guard in the SAME routine still suppresses (0)';

function Wrap(const pDecls, pBody: string): string;
begin
  Result:= 'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + pDecls
    + 'procedure P(Sender: TObject; G: TObject);' + CRLF + 'begin' + CRLF + pBody + CRLF + 'end;' + CRLF + 'end.' + CRLF;
end;

function CountHits(pFx: TC4Fx; const pName, pText: string): Integer;
begin
  pFx.Put(pName, pText);
  var Out1: string:= TDLProcess.Run(TT3.Exe, ['lint', pFx.P(pName), '--enable', RULE], pFx.Work).Both;
  Result:= TRegEx.Matches(Out1, '\[\w+\]\s+' + RULE + ':').Count;
end;

procedure TDLV250LooksLikeClass25Test.SetupFixture;
  procedure Check(pFx: TC4Fx; const pId, pName, pText: string; pWant: Integer);
  begin
    var N: Integer:= CountHits(pFx, pName, pText);
    FRec.Add(pId, N = pWant, 'hits=' + IntToStr(N) + ' want=' + IntToStr(pWant));
  end;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250-lookslikeclass');
  try
    Check(Fx, IdFixCall, 'fix1.pas', Wrap('', '  if ThenAlwaysLeaves(G) then Exit;'), 0);
    Check(Fx, IdFixScope, 'fix2.pas',
      'unit u;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF
      + 'procedure A(Sender: TObject);' + CRLF + 'begin' + CRLF + '  if Sender is TButton then Beep;' + CRLF + 'end;' + CRLF
      + 'procedure B(Sender: TObject);' + CRLF + 'begin' + CRLF + '  TButton(Sender).Caption := ''a'';' + CRLF + 'end;' + CRLF + 'end.' + CRLF, 1);

    Check(Fx, IdTpPlain, 'tp1.pas', Wrap('', '  TButton(Sender).Caption := ''a'';'), 1);
    Check(Fx, IdTpFileType, 'tp2.pas', Wrap('type' + CRLF + '  TfrmMain = class(TObject);' + CRLF, '  TfrmMain(Sender).Caption := ''a'';'), 1);
    Check(Fx, IdTpSameProc, 'tp3.pas', Wrap('', '  if Sender is TButton then' + CRLF + '    TButton(Sender).Caption := ''a'';'), 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLV250LooksLikeClass25Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250LooksLikeClass25Test.V250LooksLikeClassCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250LooksLikeClassCheck', [IdFixCall, IdFixScope, IdTpPlain, IdTpFileType, IdTpSameProc]);
  TDUnitX.RegisterTestFixture(TDLV250LooksLikeClass25Test);
end.
