unit DLT.T4fs7.ServeWireUtf8;

/// <summary>Twin of run_serve_wire_utf8.ps1: `serve` (the MCP stdio server) writes its JSON-RPC replies as UTF-8 bytes whatever --output-encoding says: ascii, utf8 and utf16 all put the same one LF-terminated 7-bit ASCII -32601 line on the wire (no NUL bytes), and a request is READ as UTF-8 (an e-acute in the method name comes back intact).</summary>
/// <remarks>Same 4 checks as the runner (1:1). The runner compares raw stdout BYTES: the twin spawns the engine with stdout redirected to a file (TT4s7.RawRun, CreateProcess with inherited file handles) and reads the bytes back; the request goes in via a stdin file. No database is needed (an unknown method). Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_serve_wire_utf8.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7ServeWireUtf8Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ServeWireUtf8Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T4fs1.Common,
  DLT.T4fs7.Common,
  DLT.T3s1.Common;

/// <summary>One serve session with pArgs-encoding pEnc: stdin = pReq, returns the raw stdout bytes.</summary>
function Wire(pFx: TC4Fx; const pEnc: string; const pReq: TBytes): TBytes;
begin
  var InP: string:= pFx.P('req.json');
  var OutP: string:= pFx.P('out-' + pEnc + '.bin');
  TFile.WriteAllBytes(InP, pReq);
  var Code: Integer:= TT4s7.RawRun(TT3.Exe, ['serve', '--output-encoding', pEnc], InP, OutP, pFx.Work, 30000);  // dl:ok large-magic-number@445a, magic-literal@445a -- REVIEWED 2026-12-08 DTEST4F: fixture position, JSON-RPC id or count copied from the runner check; REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
  if Code = -1 then
    raise EInvalidOpException.Create('serve --output-encoding ' + pEnc + ' did not exit in 30 s');
  Result:= TFile.ReadAllBytes(OutP);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function CountOf(const pB: TBytes; pByte: Byte): Integer;
begin
  Result:= 0;
  for var B: Byte in pB do
    if B = pByte then
      Inc(Result);
end;

procedure TDLT4fs7ServeWireUtf8Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-wire');
  try
    var Req: TBytes:= TEncoding.ASCII.GetBytes('{"jsonrpc":"2.0","id":7,"method":"no_such_method"}'#10);
    var Ascii: TBytes:= Wire(Fx, 'ascii', Req);
    var Txt: string:= TEncoding.ASCII.GetString(Ascii);
    var N: Integer:= Length(Ascii);
    var Clean: Boolean:= N > 1;
    for var B: Byte in Ascii do
      if (B >= $80) or (B = 0) then  // dl:ok magic-literal@2515 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
        Clean:= False;
    var OneLine: Boolean:= (N > 1) and (Ascii[N - 1] = 10) and (Ascii[N - 2] <> 13) and (CountOf(Ascii, 10) = 1);  // dl:ok magic-literal@cdaa -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(Txt);
    var Code: string:= '';
    try
      if Parsed <> nil then
        Code:= TT4s1.Str(Parsed, 'error.code');
    finally
      Parsed.Free;
    end;
    FRec.Add('S1 ascii: one LF-terminated ASCII line, a JSON-RPC -32601 reply', Clean and OneLine and (Code = '-32601'), 'bytes=' + IntToStr(N) + ' text=' + Txt);
    var W8: TBytes:= Wire(Fx, 'utf8', Req);
    FRec.Add('S2 utf8: the same UTF-8 bytes as ascii (no re-encoding)', SameBytes(W8, Ascii), 'bytes=' + IntToStr(Length(W8)) + ' (ascii ' + IntToStr(N) + '), NUL bytes=' + IntToStr(CountOf(W8, 0)));
    var W16: TBytes:= Wire(Fx, 'utf16', Req);
    FRec.Add('S3 utf16: the same UTF-8 bytes as ascii (no re-encoding)', SameBytes(W16, Ascii), 'bytes=' + IntToStr(Length(W16)) + ' (ascii ' + IntToStr(N) + '), NUL bytes=' + IntToStr(CountOf(W16, 0)));
    // S4: the request side. The method name carries U+00E9 as its raw UTF-8 bytes (C3 A9).
    var Name: string:= 'no_such_m' + Char($E9) + 'thod';  // dl:ok magic-literal@b043 -- REVIEWED 2026-12-08 DTEST4F: fixture position, column, JSON-RPC id or count copied from the runner check
    var Wm: TBytes:= Wire(Fx, 'ascii', TEncoding.UTF8.GetBytes('{"jsonrpc":"2.0","id":8,"method":"' + Name + '"}'#10));
    var P4: TJSONValue:= TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Wm));
    var Msg: string:= '';
    try
      if P4 <> nil then
        Msg:= TT4s1.Str(P4, 'error.message');
    finally
      P4.Free;
    end;
    FRec.Add('S4 a UTF-8 request is decoded as UTF-8 (method name echoed intact)', Msg = 'method not found: ' + Name, 'message=' + Msg);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs7ServeWireUtf8Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7ServeWireUtf8Test.T1ServeWireUtf8Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ServeWireUtf8Check', ['S1 ascii: one LF-terminated ASCII line, a JSON-RPC -32601 reply',
    'S2 utf8: the same UTF-8 bytes as ascii (no re-encoding)',
    'S3 utf16: the same UTF-8 bytes as ascii (no re-encoding)',
    'S4 a UTF-8 request is decoded as UTF-8 (method name echoed intact)']);
  TDUnitX.RegisterTestFixture(TDLT4fs7ServeWireUtf8Test);

end.