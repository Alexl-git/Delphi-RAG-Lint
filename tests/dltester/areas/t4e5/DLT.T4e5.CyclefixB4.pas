unit DLT.T4e5.CyclefixB4;

/// <summary>Twin of run_cyclefix_b4.ps1 (plan 2026-10-25, cycles-fix refusal recipes B4-a / B4-b / B4-c / B4-e): the F5 base-class gate of `cycles --plan` extended to locals, plain fields, TList fields and method accessors. Thirteen cases are copies of docs\examples\circular-uses-demo with Customers.pas (and Orders.pas) edited by text substitution; accepted cases must switch TOrder to TOrderBase, refused cases must name the {BAD} line.</summary>
/// <remarks>59 runner checks -> 59 tests, 1:1 (ids are "tag key text"). The runner does NOT compile the trees (that is run_cyclefix_b4_dcc.ps1, a different runner), so no compiler gate is needed; the twin runs `index --project` and `cycles --plan --library-db none` as spawned engine children against scratch copies. Category t4e5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b4.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e5')]
  TDLT4e5CyclefixB4Test = class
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
    procedure T1CyclefixB4Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e5.Common;

type
  /// <summary>One case of the runner: tag, accepted or refused, the file holding the {BAD} marker, the word the refusal must contain.</summary>
  TB4Case = record
    Tag: string;
    Accepted: Boolean;
    Word: string;
  end;

const
  CASES: array[0..12] of TB4Case = (
    (Tag: 'demo'; Accepted: True; Word: ''),
    (Tag: 'local'; Accepted: True; Word: ''),
    (Tag: 'localfor'; Accepted: True; Word: ''),
    (Tag: 'localcast'; Accepted: False; Word: 'local `LLast`'),
    (Tag: 'localtest'; Accepted: False; Word: 'local `LLast`'),
    (Tag: 'plainfield'; Accepted: True; Word: ''),
    (Tag: 'plainfieldfree'; Accepted: True; Word: ''),
    (Tag: 'plainfieldpub'; Accepted: False; Word: 'published'),
    (Tag: 'plainfieldcast'; Accepted: False; Word: 'field `FLast`'),
    (Tag: 'list'; Accepted: True; Word: ''),
    (Tag: 'listfirst'; Accepted: False; Word: 'field `FList`'),
    (Tag: 'accessor'; Accepted: True; Word: ''),
    (Tag: 'accessorvirtual'; Accepted: False; Word: ''));
  SITE_FILE = 'Customers.pas';

function IdOf(const pTag, pKey, pText: string): string;
begin
  Result:= pTag + ' ' + pKey + ' ' + pText;
end;

function Rep1(const pText, pOld, pNew: string): string;
begin
  if not ContainsStr(pText, pOld) then
    raise EArgumentException.Create('fixture edit: text not found: ' + pOld);
  Result:= pText.Replace(pOld, pNew);
end;

function AppendBeforeEnd(const pText, pAdd: string): string;
begin
  Result:= TRegEx.Replace(pText, 'end\.\s*$', pAdd + #10'end.'#10);
end;

function AddLocal(const pT: string): string;
begin
  Result:= Rep1(pT, 'function TCustomer.OrderCount: Integer;'#10'begin'#10'  Result := Length(FOrders);'#10'end;',
    'function TCustomer.OrderCount: Integer;'#10'var'#10'  LLast: TOrder;'#10'begin'#10'  Result := Length(FOrders);'#10 +
    '  if Result > 0 then'#10'  begin'#10'    LLast := FOrders[High(FOrders)];'#10'    if LLast <> nil then Result := Result + LLast.Id - LLast.Id;'#10'  end;'#10'end;');
end;

function AddField(const pT: string): string;
begin
  Result:= Rep1(pT, '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10,
    '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10'    FLast  : TOrder;'#10);
  Result:= Rep1(Result, '  FOrders[High(FOrders)] := AOrder;'#10, '  FOrders[High(FOrders)] := AOrder;'#10'  FLast := AOrder;'#10);
  Result:= Rep1(Result, '  Result := Length(FOrders);'#10, '  Result := Length(FOrders);'#10'  if Assigned(FLast) then Result := Result + FLast.Id - FLast.Id;'#10);
end;

function AddList(const pT: string): string;
begin
  Result:= pT.Replace('  Orders;   { <-- interface-section use', '  System.Generics.Collections,'#10'  Orders;   { <-- interface-section use');
  Result:= Result.Replace('    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10,
    '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }'#10'    FList  : TList<TOrder>;'#10);
  Result:= Result.Replace('  SetLength(FOrders, 0);'#10, '  SetLength(FOrders, 0);'#10'  FList := TList<TOrder>.Create;'#10);
  Result:= Result.Replace('  FOrders[High(FOrders)] := AOrder;'#10, '  FOrders[High(FOrders)] := AOrder;'#10'  FList.Add(AOrder);'#10);
  Result:= Result.Replace('  Result := Length(FOrders);'#10, '  Result := Length(FOrders) + FList.Count - FList.Count;'#10 +
    '  for var O: TOrder in FList do'#10'    if O <> nil then Result := Result + O.Id - O.Id;'#10);
end;

const
  LOCAL_LINE = '    if LLast <> nil then Result := Result + LLast.Id - LLast.Id;'#10;

/// <summary>The runner's per-case Customers.pas edit (LF text).</summary>
function EditOf(const pTag, pT: string): string;
begin
  Result:= pT;
  if pTag = 'local' then  // dl:ok string-if-chain@1207 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin mirrors the runner switch over names
    Result:= AddLocal(pT)
  else if pTag = 'localfor' then
    Result:= Rep1(pT, '  Result := Length(FOrders);'#10, '  Result := Length(FOrders);'#10'  for var O: TOrder in FOrders do'#10'    if O <> nil then Result := Result + O.Id - O.Id;'#10)
  else if pTag = 'localcast' then
    Result:= Rep1(AddLocal(pT), LOCAL_LINE, LOCAL_LINE + '    if TObject(LLast) = nil then Result := 0; {BAD}'#10)
  else if pTag = 'localtest' then
    Result:= Rep1(AddLocal(pT), LOCAL_LINE, LOCAL_LINE + '    if LLast is TObject then Inc(Result, 0); {BAD}'#10)
  else if (pTag = 'plainfield') or (pTag = 'accessor') or (pTag = 'accessorvirtual') then
    Result:= AddField(pT)
  else if pTag = 'plainfieldfree' then
  begin
    Result:= Rep1(AddField(pT), '    function OrderCount: Integer;'#10, '    function OrderCount: Integer;'#10'    destructor Destroy; override;'#10);
    Result:= AppendBeforeEnd(Result, 'destructor TCustomer.Destroy;'#10'begin'#10'  FLast.Free;'#10'  inherited Destroy;'#10'end;'#10);
  end
  else if pTag = 'plainfieldpub' then
    Result:= Rep1(AddField(pT), '    FLast  : TOrder;'#10, '  published'#10'    FLast  : TOrder; {BAD}'#10)
  else if pTag = 'plainfieldcast' then
    Result:= Rep1(AddField(pT), '  FLast := AOrder;'#10, '  FLast := AOrder;'#10'  if TObject(FLast) = nil then Exit; {BAD}'#10)
  else if pTag = 'list' then
    Result:= AddList(pT)
  else if pTag = 'listfirst' then
    Result:= Rep1(AddList(pT), '  FList.Add(AOrder);'#10, '  FList.Add(AOrder);'#10'  if FList.First = nil then Exit; {BAD}'#10);
end;

/// <summary>The runner's Orders.pas with a GetId accessor (accessor cases), LF text.</summary>
function OrdersAccessor(const pOrders: string; pVirtual: Boolean): string;  // dl:ok boolean-flag-parameter@481a -- REVIEWED 2026-12-08 DTEST4E-LINT: test helper: the flag selects the runner scenario variant, a two-case enum would add nothing
begin
  Result:= Rep1(pOrders, '    property Id: Integer read FId;', '    property Id: Integer read GetId;');
  Result:= Rep1(Result, '  public'#10'    constructor Create(', '    function GetId: Integer;'#10'  public'#10'    constructor Create(');
  Result:= AppendBeforeEnd(Result, 'function TOrder.GetId: Integer;'#10'begin'#10'  Result := FId;'#10'end;'#10);
  if pVirtual then
    Result:= Rep1(Result, '    function GetId: Integer;', '    function GetId: Integer; virtual;');
end;

function ExpectOf(const pTag: string): TArray<string>;
begin
  if pTag = 'demo' then  // dl:ok string-if-chain@7253 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin mirrors the runner switch over names
    Result:= ['FOrders: TArray<TOrderBase>;']
  else if pTag = 'local' then
    Result:= ['  LLast: TOrderBase;']
  else if pTag = 'localfor' then
    Result:= ['  for var O: TOrderBase in FOrders do']
  else if (pTag = 'plainfield') then
    Result:= ['    FLast  : TOrderBase;', 'AddOrder(const AOrder: TOrderBase)']
  else if pTag = 'plainfieldfree' then
    Result:= ['    FLast  : TOrderBase;']
  else if pTag = 'list' then
    Result:= ['    FList  : TList<TOrderBase>;', '  FList := TList<TOrderBase>.Create;', '  for var O: TOrderBase in FList do']
  else if pTag = 'accessor' then
    Result:= ['function GetId: Integer; virtual; abstract;', 'function GetId: Integer; override;']
  else
    Result:= nil;
end;

/// <summary>The runner's New-Case + Get-Plan: copies the demo, edits Customers.pas (and Orders.pas), writes Demo.dpr / Demo.dproj, indexes it and returns the plan text (CR removed) and exit code.</summary>
function PlanOf(pFx: TC4Fx; const pTag: string; out pRoot: string; out pExit: Integer): string;
begin
  pRoot:= pFx.P(pTag);
  TT5.CopyMasks('docs\examples\circular-uses-demo', pRoot, ['*.pas']);
  var Cu: string:= TPath.Combine(pRoot, SITE_FILE);
  var Text: string:= TFile.ReadAllText(Cu, TEncoding.ASCII).Replace(#13#10, #10);
  pFx.Put(pTag + '\' + SITE_FILE, EditOf(pTag, Text));
  if (pTag = 'accessor') or (pTag = 'accessorvirtual') then
    pFx.Put(pTag + '\Orders.pas', OrdersAccessor(TFile.ReadAllText(TPath.Combine(pRoot, 'Orders.pas'), TEncoding.ASCII).Replace(#13#10, #10), pTag = 'accessorvirtual'));
  pFx.Put(pTag + '\Demo.dpr', 'program Demo;'#10#10'uses'#10'  Customers in ''Customers.pas'','#10'  Orders in ''Orders.pas'';'#10#10'begin'#10'end.'#10);
  pFx.Put(pTag + '\Demo.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup><MainSource>Demo.dpr</MainSource></PropertyGroup>'#10 +
    '  <ItemGroup>'#10'    <DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
    '    <DCCReference Include="Customers.pas"/>'#10'    <DCCReference Include="Orders.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);  // dl:ok duplicate-code@ac07 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Db: string:= pFx.P(pTag + '.sqlite');
  TT3.Go(pFx, ['index', '--project', pFx.P(pTag + '\Demo.dproj'), '--db', Db]);
  var R: TDLProcResult:= TT3.Go(pFx, ['cycles', '--db', Db, '--plan', '--library-db', 'none']);
  pExit:= R.ExitCode;
  Result:= R.StdOut.Replace(#13, '');
end;

function BadLine(const pPath: string): Integer;
begin
  Result:= 0;
  var L: TArray<string>:= TFile.ReadAllLines(pPath, TEncoding.ASCII);
  for var K: Integer:= 0 to High(L) do
    if ContainsStr(L[K], '{BAD}') then
      Exit(K + 1);
end;

function FirstMatch(const pText, pRx: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, pRx, [roMultiLine]);
  Result:= (if M.Success then M.Value else '');
end;

procedure TDLT4e5CyclefixB4Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e5cyclefixb4');
  try
    for var C: TB4Case in CASES do
    begin
      var Root: string;
      var Ex: Integer;
      var Plan: string:= PlanOf(Fx, C.Tag, Root, Ex);
      if C.Tag = 'accessorvirtual' then
      begin
        FRec.Add(IdOf(C.Tag, 'r1', 'TOrder gets no base class'), not TRegEx.IsMatch(Plan, 'TOrder = class\(TOrderBase\)', [roIgnoreCase]), '');
        FRec.Add(IdOf(C.Tag, 'r2', 'the plan names the accessor and its directive'),
          ContainsStr(Plan, 'property `Id` is read or written through method `GetId`, which already carries directives'), Plan);
      end
      else if C.Accepted then  // dl:ok duplicate-code@7469 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
      begin
        FRec.Add(IdOf(C.Tag, 'a0', 'planned (exit 0)'), Ex = 0, 'exit=' + IntToStr(Ex));
        var Refused: string:= FirstMatch(Plan, '^.*refused: base-class.*$');
        FRec.Add(IdOf(C.Tag, 'a1', 'no base-class refusal'), Refused = '', Refused);
        FRec.Add(IdOf(C.Tag, 'a2', 'TOrder gets the base class TOrderBase'), TRegEx.IsMatch(Plan, 'TOrder = class\(TOrderBase\)', [roIgnoreCase]), '');
        var K: Integer:= 3;  // dl:ok magic-literal@296e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
        for var E: string in ExpectOf(C.Tag) do
        begin
          FRec.Add(IdOf(C.Tag, 'a' + IntToStr(K), 'the plan switches: ' + E), ContainsStr(Plan, E), '');
          Inc(K);
        end;
      end
      else
      begin
        var Line: Integer:= BadLine(TPath.Combine(Root, SITE_FILE));
        FRec.Add(IdOf(C.Tag, 'ctl', 'the {BAD} marker is in ' + SITE_FILE), Line > 0, 'line=' + IntToStr(Line));  // dl:ok duplicate-code@6fe2 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
        FRec.Add(IdOf(C.Tag, 'r0', 'planned (exit 0)'), Ex = 0, 'exit=' + IntToStr(Ex));
        var Refused: string:= FirstMatch(Plan, '^.*`TOrder` \(class.*refused: base-class.*$');
        FRec.Add(IdOf(C.Tag, 'r1', 'TOrder is refused with base-class'), Refused <> '', '');
        FRec.Add(IdOf(C.Tag, 'r2', 'the refusal names ' + SITE_FILE + ' at the {BAD} line'),
          ContainsStr(Refused, 'refused: base-class -- `' + SITE_FILE + ':' + IntToStr(Line) + '`'), Refused);
        if C.Word <> '' then
          FRec.Add(IdOf(C.Tag, 'r3', 'the refusal says ''' + C.Word + ''''), ContainsStr(Refused, C.Word), Refused);
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e5CyclefixB4Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e5CyclefixB4Test.T1CyclefixB4Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: TB4Case in CASES do
    if C.Tag = 'accessorvirtual' then
      Result:= Result + [IdOf(C.Tag, 'r1', 'TOrder gets no base class'), IdOf(C.Tag, 'r2', 'the plan names the accessor and its directive')]
    else if C.Accepted then
    begin
      Result:= Result + [IdOf(C.Tag, 'a0', 'planned (exit 0)'), IdOf(C.Tag, 'a1', 'no base-class refusal'), IdOf(C.Tag, 'a2', 'TOrder gets the base class TOrderBase')];
      var K: Integer:= 3;  // dl:ok magic-literal@296e -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      for var E: string in ExpectOf(C.Tag) do
      begin
        Result:= Result + [IdOf(C.Tag, 'a' + IntToStr(K), 'the plan switches: ' + E)];
        Inc(K);
      end;
    end
    else
    begin
      Result:= Result + [IdOf(C.Tag, 'ctl', 'the {BAD} marker is in ' + SITE_FILE), IdOf(C.Tag, 'r0', 'planned (exit 0)'),
        IdOf(C.Tag, 'r1', 'TOrder is refused with base-class'), IdOf(C.Tag, 'r2', 'the refusal names ' + SITE_FILE + ' at the {BAD} line')];
      if C.Word <> '' then
        Result:= Result + [IdOf(C.Tag, 'r3', 'the refusal says ''' + C.Word + '''')];
    end;
end;

initialization
  TC4Registry.Add('T1CyclefixB4Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e5CyclefixB4Test);

end.
