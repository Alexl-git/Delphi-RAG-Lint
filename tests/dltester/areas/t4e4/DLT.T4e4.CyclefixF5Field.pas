unit DLT.T4e4.CyclefixF5Field;

/// <summary>Twin of run_cyclefix_f5_field.ps1 (owner ruling D1 (a+), 2026-10-25): `cycles --plan` step F5 switches a FIELD of type TArray<TX> to the base class TXBase when every ref to it is SetLength / Length / High / Low, a store, or a read of a pulled member (and the field is not published and not read outside its unit); otherwise it refuses at the offending site.</summary>
/// <remarks>36 runner checks -> 36 tests, 1:1: two accepted cases (demo, memberread) x 5 checks, six refused cases (bare, elemvalue, passed, returned, published, crossunit) x 4 checks (ctl, r0, r1, r2) plus r3 for published and crossunit. Every case is a copy of docs\examples\circular-uses-demo with Customers.pas edited by text substitution (LF in memory, CRLF on disk); a refused case marks the line the refusal must name with a {BAD} comment and the expected line is read from the SOURCE. The ids carry the case tag; the runner's run-time line numbers go into the failure message. The engine is a spawned engine; `cycles --plan` compiles nothing. Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_f5_field.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4CyclefixF5FieldTest = class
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
    procedure T1CyclefixF5FieldCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.Process,
  DLT.T4e4.Common;


type
  /// <summary>One case of the runner: tag, kind (accepted / refused), the file holding the {BAD} marker, the word the refusal must contain.</summary>
  TF5Case = record
    Tag: string;
    Accepted: Boolean;
    SiteFile: string;
    Word: string;
  end;

const
  CASES: array[0..7] of TF5Case = (
    (Tag: 'demo'; Accepted: True; SiteFile: ''; Word: ''),
    (Tag: 'memberread'; Accepted: True; SiteFile: ''; Word: ''),
    (Tag: 'bare'; Accepted: False; SiteFile: 'Customers.pas'; Word: ''),
    (Tag: 'elemvalue'; Accepted: False; SiteFile: 'Customers.pas'; Word: ''),
    (Tag: 'passed'; Accepted: False; SiteFile: 'Customers.pas'; Word: ''),
    (Tag: 'returned'; Accepted: False; SiteFile: 'Customers.pas'; Word: ''),
    (Tag: 'published'; Accepted: False; SiteFile: 'Customers.pas'; Word: 'published'),
    (Tag: 'crossunit'; Accepted: False; SiteFile: 'Vip.pas'; Word: 'outside'));
  DECL_ORDERCOUNT = '    function OrderCount: Integer;'#10;
  PRIVATE_NAME = '  private'#10'    FName  : string;'#10;
  VIP_UNIT = 'unit Vip;'#10#10'interface'#10#10'uses'#10'  Customers;'#10#10'type'#10'  TVipCustomer = class(TCustomer)'#10 +
    '  public'#10'    function Doubled: Integer;'#10'  end;'#10#10'implementation'#10#10'function TVipCustomer.Doubled: Integer;'#10 +
    'begin'#10'  Result := 2 * Length(FOrders); {BAD}'#10'end;'#10#10'end.'#10;

function IdOf(const pTag, pKey, pText: string): string;
begin
  Result:= pTag + ' ' + pKey + ' ' + pText;
end;

function Replace1(const pText, pOld, pNew: string): string;  // dl:ok data-clump@5e8b -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: the same argument group is the runner command line, repeated per scenario
begin
  if not ContainsStr(pText, pOld) then
    raise EArgumentException.Create('fixture edit: text not found: ' + pOld);
  Result:= pText.Replace(pOld, pNew);
end;

/// <summary>The runner's per-case Customers.pas edit (text in LF form).</summary>
function EditOf(const pTag, pText: string): string;
begin
  Result:= pText;
  if pTag = 'memberread' then  // dl:ok string-if-chain@4efe -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin mirrors the runner switch over names
  begin
    Result:= Replace1(Result, DECL_ORDERCOUNT, DECL_ORDERCOUNT + '    function FirstId: Integer;'#10);
    Result:= TRegEx.Replace(Result, 'end\.\s*$', 'function TCustomer.FirstId: Integer;'#10'begin'#10'  Result := FOrders[0].Id;'#10'end;'#10#10'end.'#10);
  end
  else if pTag = 'bare' then
    Result:= Replace1(Result, '  Result := Length(FOrders);', '  var LAll := FOrders; {BAD}'#10'  Result := Length(LAll);')
  else if pTag = 'elemvalue' then
    Result:= Replace1(Result, '  Result := Length(FOrders);', '  var LFirst := FOrders[0]; {BAD}'#10'  Result := Length(FOrders) + Ord(LFirst = nil);')
  else if pTag = 'passed' then
    Result:= Replace1(Result, '  Result := Length(FOrders);', '  Result := Length(Copy(FOrders)); {BAD}')
  else if pTag = 'returned' then
  begin
    Result:= Replace1(Result, DECL_ORDERCOUNT, DECL_ORDERCOUNT + '    function AllOrders: TArray<TOrder>;'#10);
    Result:= TRegEx.Replace(Result, 'end\.\s*$', 'function TCustomer.AllOrders: TArray<TOrder>;'#10'begin'#10'  Result := FOrders; {BAD}'#10'end;'#10#10'end.'#10);
  end
  else if pTag = 'published' then
  begin
    Result:= Replace1(Result, PRIVATE_NAME, PRIVATE_NAME + '  published'#10);
    Result:= Replace1(Result, '    FOrders: TArray<TOrder>;', '    FOrders: TArray<TOrder>; {BAD}');
  end
  else if pTag = 'crossunit' then
    Result:= Replace1(Result, PRIVATE_NAME, PRIVATE_NAME + '  protected'#10);
end;

/// <summary>The runner's New-Case + Get-Plan: copies the demo, edits it, indexes it and returns the plan text (CR removed) and the plan exit code.</summary>
function PlanOf(pFx: TC4Fx; const pTag: string; out pRoot: string; out pExit: Integer): string;
begin
  pRoot:= pFx.P(pTag);
  TT4.CopyMasks('docs\examples\circular-uses-demo', pRoot, ['*.pas']);
  var Cu: string:= TPath.Combine(pRoot, 'Customers.pas');
  var Text: string:= TFile.ReadAllText(Cu, TEncoding.ASCII).Replace(#13#10, #10);
  pFx.Put(pTag + '\Customers.pas', EditOf(pTag, Text));
  var Units: TArray<string>:= ['Customers', 'Orders'];
  if pTag = 'crossunit' then
  begin
    pFx.Put(pTag + '\Vip.pas', VIP_UNIT);
    Units:= Units + ['Vip'];
  end;
  var UsesText: string:= '';
  var Refs: string:= '';
  for var K: Integer:= 0 to High(Units) do
  begin
    UsesText:= UsesText + (if K > 0 then ','#10 else '') + '  ' + Units[K] + ' in ''' + Units[K] + '.pas''';
    Refs:= Refs + '    <DCCReference Include="' + Units[K] + '.pas"/>'#10;
  end;
  pFx.Put(pTag + '\Demo.dpr', 'program Demo;'#10#10'uses'#10 + UsesText + ';'#10#10'begin'#10'end.'#10);
  pFx.Put(pTag + '\Demo.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup><MainSource>Demo.dpr</MainSource></PropertyGroup>'#10 +
    '  <ItemGroup>'#10'    <DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 + Refs + '  </ItemGroup>'#10'</Project>'#10);
  var Db: string:= pFx.P(pTag + '.sqlite');
  TT3.Go(pFx, ['index', '--project', pFx.P(pTag + '\Demo.dproj'), '--db', Db]);
  var R: TDLProcResult:= TT3.Go(pFx, ['cycles', '--db', Db, '--plan', '--library-db', 'none']);
  pExit:= R.ExitCode;
  Result:= R.StdOut.Replace(#13, '');
end;

/// <summary>The 1-based line of the {BAD} marker in a file, 0 when none.</summary>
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

procedure TDLT4e4CyclefixF5FieldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4cyclefixf5field');
  try
    for var C: TF5Case in CASES do
    begin
      var Root: string;
      var Ex: Integer;
      var Plan: string:= PlanOf(Fx, C.Tag, Root, Ex);
      if C.Accepted then
      begin
        FRec.Add(IdOf(C.Tag, 'a0', 'planned (exit 0)'), Ex = 0, 'exit=' + IntToStr(Ex));
        var Refused: string:= FirstMatch(Plan, '^.*refused: base-class.*$');
        FRec.Add(IdOf(C.Tag, 'a1', 'no base-class refusal'), Refused = '', Refused);
        FRec.Add(IdOf(C.Tag, 'a2', 'TOrder gets the base class TOrderBase'), TRegEx.IsMatch(Plan, 'TOrder = class\(TOrderBase\)', [roIgnoreCase]), '');
        FRec.Add(IdOf(C.Tag, 'a3', 'the field switches to TArray<TOrderBase>'), TRegEx.IsMatch(Plan, 'FOrders\s*:\s*TArray<TOrderBase>;', [roIgnoreCase]), '');
        FRec.Add(IdOf(C.Tag, 'a4', 'the stored parameter switches to TOrderBase'), TRegEx.IsMatch(Plan, 'AddOrder\(const AOrder: TOrderBase\)', [roIgnoreCase]), '');
      end
      else
      begin
        var Line: Integer:= BadLine(TPath.Combine(Root, C.SiteFile));
        FRec.Add(IdOf(C.Tag, 'ctl', 'the {BAD} marker is in ' + C.SiteFile), Line > 0, 'line=' + IntToStr(Line));
        FRec.Add(IdOf(C.Tag, 'r0', 'planned (exit 0)'), Ex = 0, 'exit=' + IntToStr(Ex));
        var Refused: string:= FirstMatch(Plan, '^.*`TOrder` \(class.*refused: base-class.*$');
        FRec.Add(IdOf(C.Tag, 'r1', 'TOrder is refused with base-class'), Refused <> '', '');
        FRec.Add(IdOf(C.Tag, 'r2', 'the refusal names ' + C.SiteFile + ' at the {BAD} line'),
          ContainsStr(Refused, 'refused: base-class -- `' + C.SiteFile + ':' + IntToStr(Line) + '`'), Refused);
        if C.Word <> '' then
          FRec.Add(IdOf(C.Tag, 'r3', 'the refusal says ''' + C.Word + ''''), ContainsStr(Refused, C.Word), Refused);
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4CyclefixF5FieldTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4CyclefixF5FieldTest.T1CyclefixF5FieldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var C: TF5Case in CASES do
    if C.Accepted then
      Result:= Result + [IdOf(C.Tag, 'a0', 'planned (exit 0)'), IdOf(C.Tag, 'a1', 'no base-class refusal'),
        IdOf(C.Tag, 'a2', 'TOrder gets the base class TOrderBase'), IdOf(C.Tag, 'a3', 'the field switches to TArray<TOrderBase>'),
        IdOf(C.Tag, 'a4', 'the stored parameter switches to TOrderBase')]
    else
    begin
      Result:= Result + [IdOf(C.Tag, 'ctl', 'the {BAD} marker is in ' + C.SiteFile), IdOf(C.Tag, 'r0', 'planned (exit 0)'),
        IdOf(C.Tag, 'r1', 'TOrder is refused with base-class'), IdOf(C.Tag, 'r2', 'the refusal names ' + C.SiteFile + ' at the {BAD} line')];
      if C.Word <> '' then
        Result:= Result + [IdOf(C.Tag, 'r3', 'the refusal says ''' + C.Word + '''')];
    end;
end;

initialization
  TC4Registry.Add('T1CyclefixF5FieldCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4CyclefixF5FieldTest);

end.