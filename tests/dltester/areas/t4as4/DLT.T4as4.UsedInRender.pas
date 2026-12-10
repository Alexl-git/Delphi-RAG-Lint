unit DLT.T4as4.UsedInRender;

/// <summary>Twin of run_used_in_render.ps1: `document` renders `Used in:` for properties (with [r]/[w]/[rw] access), `Used in (via property X):` for accessors, nothing for unused or non-property members, hover shows the same, a second run is byte-identical, and a cross-DB (extra store) run finds uses an alone run cannot.</summary>
/// <remarks>Same 18 checks as the runner, in the runner's order (the document / index steps mutate one fixture); every engine call is spawned. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_used_in_render.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UsedInRenderTest = class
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
    procedure T4UsedInCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as4.Fixtures;

/// The `///` block directly above the first line containing a declaration text; empty when none.
function BlockAbove(const pPath, pDecl: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= TFile.ReadAllText(pPath, TEncoding.ASCII).Split([#13#10]);
  var At: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pDecl) then
    begin
      At:= I;
      Break;
    end;
  if At < 0 then
    Exit;
  var J: Integer:= At - 1;
  while (J >= 0) and Ls[J].TrimLeft.StartsWith('///') do
  begin
    Result:= Ls[J] + (if Result = '' then '' else #10) + Result;
    Dec(J);
  end;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure Index(pFx: TC4Fx; const pDir, pDb: string);
begin
  var R: TDLProcResult:= TT4.Go(pFx, ['index', pDir, '--db', pDb]);
  if R.ExitCode <> 0 then
    raise Exception.Create('index exit ' + IntToStr(R.ExitCode));  // dl:ok raise-bare-exception@dd1e -- REVIEWED 2026-12-07 DTEST4A: reviewed fixture/twin code
end;

function SameFile(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLT4as4UsedInRenderTest.SetupFixture;
const
  VIA = 'Used in \(via property Value\): [^<]*';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4usedin');
  var Fy: TC4Fx:= TC4Fx.Create('t4as4usedinx');
  try
    Fx.Put('uProv.pas', TT44Fix.UsedInRender1);
    Fx.Put('uCons.pas', TT44Fix.UsedInRender2);
    var FP: string:= Fx.P('uProv.pas');
    var Db: string:= Fx.P('p.sqlite');
    Index(Fx, Fx.Work, Db);
    var Md: string:= TT4.Go(Fx, ['hover', '--qname', 'uProv.TProvider.Value', '--format', 'md', '--db', Db]).StdOut;
    FRec.Add('8 hover md: Used in:', Rx(Md, 'Used in: [^\n]*uCons\.TConsumer\.Go \(uCons\.pas\) \[rw\]'), Md);
    var Js: string:= TT4.Go(Fx, ['hover', '--qname', 'uProv.TProvider.Value', '--format', 'json', '--db', Db]).StdOut;
    var Hits: Integer:= 0;
    var Jv: TJSONValue:= TJSONObject.ParseJSONValue(Js);
    try
      var Facts: TJSONValue:= nil;
      if Jv is TJSONArray then
      begin
        for var E: TJSONValue in TJSONArray(Jv) do
          Facts:= E.FindValue('facts');
      end
      else if Jv <> nil then
        Facts:= Jv.FindValue('facts');
      if Facts is TJSONArray then
        for var V: TJSONValue in TJSONArray(Facts) do
          if V.Value.StartsWith('Used in: ') and V.Value.Contains('[rw]') then
            Inc(Hits);
    finally
      Jv.Free;
    end;
    FRec.Add('9 hover json: facts[] Used in:', Hits = 1, Js);
    var Ec: Integer:= TT4.Go(Fx, ['document', '--unit', FP, '--db', Db, '--apply', '--no-backup']).ExitCode;
    for var Q: string in ['Value', 'Flag', 'Unused'] do
    begin
      Index(Fx, Fx.Work, Db);
      var Rc: Integer:= TT4.Go(Fx, ['document', '--qname', 'uProv.TProvider.' + Q, '--db', Db, '--apply', '--no-backup']).ExitCode;
      if Rc <> 0 then
        Ec:= Rc;
    end;
    var BWork: string:= BlockAbove(FP, 'procedure Work;');
    var BValue: string:= BlockAbove(FP, 'property Value:');
    var BFlag: string:= BlockAbove(FP, 'property Flag:');
    var BUnus: string:= BlockAbove(FP, 'property Unused:');
    FRec.Add('1 Work: Called from: uCons.TConsumer.Go', (Ec = 0) and BWork.Contains('Called from: uCons.TConsumer.Go (uCons.pas)'), 'ec=' + IntToStr(Ec) + ' block=[' + BWork + ']');
    FRec.Add('2 Value: Work [rw]', Rx(BValue, 'Used in: [^<]*uProv\.TProvider\.Work \(uProv\.pas\) \[rw\]'), BValue);
    FRec.Add('3 Value: Go [rw]', Rx(BValue, 'Used in: [^<]*uCons\.TConsumer\.Go \(uCons\.pas\) \[rw\]'), BValue);
    FRec.Add('4 Flag: Work [w] and Go [rw]', Rx(BFlag, 'Used in: [^<]*uProv\.TProvider\.Work \(uProv\.pas\) \[w\]') and Rx(BFlag, 'Used in: [^<]*uCons\.TConsumer\.Go \(uCons\.pas\) \[rw\]'), BFlag);
    FRec.Add('5 Value/Flag: no Used by: line', not BValue.Contains('Used by:') and not BFlag.Contains('Used by:') and (BValue <> '') and (BFlag <> ''), 'Value=[' + BValue + '] Flag=[' + BFlag + ']');
    FRec.Add('6 Work: no Used in: line', not BWork.Contains('Used in:'), BWork);
    FRec.Add('7 Unused: no Used in: line', not BUnus.Contains('Used in:'), BUnus);
    var Before: TBytes:= TFile.ReadAllBytes(FP);
    Index(Fx, Fx.Work, Db);
    var D2: TDLProcResult:= TT4.Go(Fx, ['document', '--qname', 'uProv.TProvider.Value', '--db', Db, '--apply', '--no-backup']);
    FRec.Add('10 second document run is byte-identical', (D2.ExitCode = 0) and SameFile(Before, TFile.ReadAllBytes(FP)), D2.Both);
    Index(Fx, Fx.Work, Db);
    var MdG: string:= TT4.Go(Fx, ['hover', '--qname', 'uProv.TProvider.GetValue', '--format', 'md', '--db', Db]).StdOut;
    for var Q: string in ['GetValue', 'SetValue'] do
    begin
      Index(Fx, Fx.Work, Db);
      TT4.Go(Fx, ['document', '--qname', 'uProv.TProvider.' + Q, '--db', Db, '--apply', '--no-backup']);
    end;
    var BGet: string:= BlockAbove(FP, 'function GetValue:');
    var BSet: string:= BlockAbove(FP, 'procedure SetValue(');
    BWork:= BlockAbove(FP, 'procedure Work;');
    BFlag:= BlockAbove(FP, 'property Flag:');
    FRec.Add('11 GetValue: Called from: kept + via Value Work [r], Go [r]', BGet.Contains('Called from:') and Rx(BGet, VIA + 'uProv\.TProvider\.Work \(uProv\.pas\) \[r\]') and
      Rx(BGet, VIA + 'uCons\.TConsumer\.Go \(uCons\.pas\) \[r\]'), BGet);
    FRec.Add('12 SetValue: via Value Work [w], Go [w]', Rx(BSet, VIA + 'uProv\.TProvider\.Work \(uProv\.pas\) \[w\]') and Rx(BSet, VIA + 'uCons\.TConsumer\.Go \(uCons\.pas\) \[w\]'), BSet);
    FRec.Add('13 hover md GetValue: Used in (via property Value):', Rx(MdG, VIA + 'uCons\.TConsumer\.Go \(uCons\.pas\) \[r\]'), MdG);
    FRec.Add('14 Work / Flag: no via line', not BWork.Contains('Used in (via') and not BFlag.Contains('Used in (via') and (BFlag <> ''), 'Work=[' + BWork + '] Flag=[' + BFlag + ']');
    Before:= TFile.ReadAllBytes(FP);
    Index(Fx, Fx.Work, Db);
    var D4: TDLProcResult:= TT4.Go(Fx, ['document', '--qname', 'uProv.TProvider.GetValue', '--db', Db, '--apply', '--no-backup']);
    FRec.Add('18 idempotence: second document on GetValue is byte-identical', (D4.ExitCode = 0) and BGet.Contains('Used in (via') and SameFile(Before, TFile.ReadAllBytes(FP)), D4.Both);
    // cross-DB (extra-store) uses: A = the declaring unit alone, B = the same unit plus a user.
    Fy.Put('a\uXProv.pas', TT44Fix.UsedInRender3);
    Fy.Put('b\uXProv.pas', TT44Fix.UsedInRender3);
    Fy.Put('b\uUser.pas', TT44Fix.UsedInRender4);
    var DbA: string:= Fy.P('a.sqlite');
    var DbB: string:= Fy.P('b.sqlite');
    TT4.Go(Fy, ['index', Fy.P('a'), '--db', DbA]);
    TT4.Go(Fy, ['index', Fy.P('b'), '--db', DbB]);
    var FXA: string:= Fy.P('a\uXProv.pas');
    var Pristine: TBytes:= TFile.ReadAllBytes(FXA);
    for var Q: string in ['Flag', 'GetValue'] do
    begin
      TT4.Go(Fy, ['index', Fy.P('a'), '--db', DbA]);
      TT4.Go(Fy, ['document', '--qname', 'uXProv.TXProv.' + Q, '--db', DbA, '--apply', '--no-backup']);
    end;
    var AOnly: string:= TFile.ReadAllText(FXA, TEncoding.ASCII);
    FRec.Add('17 POSITIVE CONTROL: --db A alone writes no Used in', not AOnly.Contains('Used in'), AOnly);
    TFile.WriteAllBytes(FXA, Pristine);
    for var Q: string in ['Flag', 'GetValue'] do
    begin
      TT4.Go(Fy, ['index', Fy.P('a'), '--db', DbA]);
      TT4.Go(Fy, ['document', '--qname', 'uXProv.TXProv.' + Q, '--db', DbA, '--db', DbB, '--apply', '--no-backup']);
    end;
    var BXFlag: string:= BlockAbove(FXA, 'property Flag:');
    var BXGet: string:= BlockAbove(FXA, 'function GetValue:');
    FRec.Add('15 cross-DB Flag: Used in: uUser.TUser.Run [rw], no Used by:', Rx(BXFlag, 'Used in: [^<]*uUser\.TUser\.Run \(uUser\.pas\) \[rw\]') and not BXFlag.Contains('Used by:'), BXFlag);
    FRec.Add('16 cross-DB GetValue: via property Value uUser.TUser.Run [r]', Rx(BXGet, 'Used in \(via property Value\): [^<]*uUser\.TUser\.Run \(uUser\.pas\) \[r\]'), BXGet);
  finally
    Fy.Free;
    Fx.Free;
  end;
end;

procedure TDLT4as4UsedInRenderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UsedInRenderTest.T4UsedInCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4UsedInCheck', ['1 Work: Called from: uCons.TConsumer.Go', '2 Value: Work [rw]', '3 Value: Go [rw]', '4 Flag: Work [w] and Go [rw]', '5 Value/Flag: no Used by: line',
    '6 Work: no Used in: line', '7 Unused: no Used in: line', '8 hover md: Used in:', '9 hover json: facts[] Used in:', '10 second document run is byte-identical',
    '11 GetValue: Called from: kept + via Value Work [r], Go [r]', '12 SetValue: via Value Work [w], Go [w]', '13 hover md GetValue: Used in (via property Value):',
    '14 Work / Flag: no via line', '15 cross-DB Flag: Used in: uUser.TUser.Run [rw], no Used by:', '16 cross-DB GetValue: via property Value uUser.TUser.Run [r]',
    '17 POSITIVE CONTROL: --db A alone writes no Used in', '18 idempotence: second document on GetValue is byte-identical']);
  TDUnitX.RegisterTestFixture(TDLT4as4UsedInRenderTest);

end.
