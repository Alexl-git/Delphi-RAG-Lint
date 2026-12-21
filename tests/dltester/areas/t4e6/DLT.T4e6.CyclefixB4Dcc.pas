unit DLT.T4e6.CyclefixB4Dcc;

/// <summary>Twin of run_cyclefix_b4_dcc.ps1: the F5 base-class plan for a LOCAL, a for-in variable, a TList&lt;TOrder&gt;, a PLAIN
/// FIELD (with and without a destructor freeing it) and a field read through an accessor, in docs\examples\circular-uses-demo,
/// followed by tools\follow-cycle-plan.ps1, compiles and the program prints what the untouched build printed.</summary>
/// <remarks>FIXDCC: the per-tree script is TT4e6F5Demo (DLT.T4e6.CyclefixF5FieldDcc): trees in a TT4e6Fx scratch folder, every
/// msbuild through TT4e6.GatedBat, index / `cycles` in-process on scratch DBs, the follower native (DLT.T170ag.Follow, 2.2 PSF22C2). rsvars.bat missing
/// -> the runner's SKIP text for every id. 6 trees x 7 checks + positive control 2: 44 checks -> 44 tests. Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_b4_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixB4DccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixB4DccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T4e.Dcc,
  DLT.T4e6.CyclefixF5FieldDcc,
  DLT.T4e6.Common;

const
  CHECK3 = 'Customers.pas no longer names TOrder as a type';
  PC0 = 'pc0 the field line was changed back';
  PC1 = 'pc1 it does NOT compile (the build check has teeth)';
  TREES: array[0..5] of string = ('local', 'localfor', 'list', 'plainfield', 'plainfieldfree', 'accessor');
  CRLF = #13#10;
  FORDERS_LINE = '    FOrders: TArray<TOrder>;   { references TOrder from Orders -> forces the uses }' + CRLF;
  ADD_LINE = '  FOrders[High(FOrders)] := AOrder;' + CRLF;
  COUNT_LINE = '  Result := Length(FOrders);' + CRLF;
  END_RX = 'end\.\s*$';

function Ids: TArray<string>;
begin
  Result:= nil;
  for var T: string in TREES do
    Result:= Result + TT4e6F5Demo.TreeIds(T, CHECK3);
  Result:= Result + [PC0, PC1];
end;

function NoTOrderType(const pText: string): Boolean;
begin
  Result:= not C4Rx(pText, ':\s*TOrder\b');
end;

/// <summary>$addField: FLast: TOrder, assigned in AddOrder, read in OrderCount.</summary>
function EditAddField(const pText: string): string;
begin
  Result:= pText.Replace(FORDERS_LINE, FORDERS_LINE + '    FLast  : TOrder;' + CRLF);
  Result:= Result.Replace(ADD_LINE, ADD_LINE + '  FLast := AOrder;' + CRLF);
  Result:= Result.Replace(COUNT_LINE, COUNT_LINE + '  if Assigned(FLast) then Result := Result + FLast.Id - FLast.Id;' + CRLF);
end;

/// <summary>'local': LLast: TOrder in OrderCount.</summary>
function EditLocal(const pText: string): string;
begin
  Result:= pText.Replace('function TCustomer.OrderCount: Integer;' + CRLF + 'begin' + CRLF + '  Result := Length(FOrders);' + CRLF +
    'end;', 'function TCustomer.OrderCount: Integer;' + CRLF + 'var' + CRLF + '  LLast: TOrder;' + CRLF + 'begin' + CRLF +
    '  Result := Length(FOrders);' + CRLF + '  if Result > 0 then' + CRLF + '  begin' + CRLF +
    '    LLast := FOrders[High(FOrders)];' + CRLF + '    if LLast <> nil then Result := Result + LLast.Id - LLast.Id;' + CRLF +
    '  end;' + CRLF + 'end;');
end;

/// <summary>'localfor': for var O: TOrder in FOrders.</summary>
function EditLocalFor(const pText: string): string;
begin
  Result:= pText.Replace(COUNT_LINE, COUNT_LINE + '  for var O: TOrder in FOrders do' + CRLF +
    '    if O <> nil then Result := Result + O.Id - O.Id;' + CRLF);
end;

/// <summary>$addList: FList: TList&lt;TOrder&gt; (B4-c).</summary>
function EditAddList(const pText: string): string;
begin
  Result:= pText.Replace('  Orders;   { <-- interface-section use', '  System.Generics.Collections,' + CRLF +
    '  Orders;   { <-- interface-section use');
  Result:= Result.Replace(FORDERS_LINE, FORDERS_LINE + '    FList  : TList<TOrder>;' + CRLF);
  Result:= Result.Replace('  SetLength(FOrders, 0);' + CRLF, '  SetLength(FOrders, 0);' + CRLF + '  FList := TList<TOrder>.Create;' +
    CRLF);
  Result:= Result.Replace(ADD_LINE, ADD_LINE + '  FList.Add(AOrder);' + CRLF);
  Result:= Result.Replace(COUNT_LINE, '  Result := Length(FOrders) + FList.Count - FList.Count;' + CRLF +
    '  for var O: TOrder in FList do' + CRLF + '    if O <> nil then Result := Result + O.Id - O.Id;' + CRLF);
end;

/// <summary>'plainfieldfree': $addField plus a destructor calling FLast.Free.</summary>
function EditPlainFieldFree(const pText: string): string;
begin
  var T: string:= EditAddField(pText).Replace('    function OrderCount: Integer;' + CRLF, '    function OrderCount: Integer;' + CRLF +
    '    destructor Destroy; override;' + CRLF);
  Result:= TRegEx.Replace(T, END_RX, 'destructor TCustomer.Destroy;' + CRLF + 'begin' + CRLF + '  FLast.Free;' + CRLF +
    '  inherited Destroy;' + CRLF + 'end;' + CRLF + CRLF + 'end.' + CRLF, [roIgnoreCase]);
end;

/// <summary>'accessor' Orders.pas edit: Id read through GetId (B4-e).</summary>
function EditOrdersAccessor(const pText: string): string;
begin
  var T: string:= pText.Replace('    property Id: Integer read FId;', '    property Id: Integer read GetId;').Replace(
    '  public' + CRLF + '    constructor Create(', '    function GetId: Integer;' + CRLF + '  public' + CRLF + '    constructor Create(');
  Result:= TRegEx.Replace(T, END_RX, 'function TOrder.GetId: Integer;' + CRLF + 'begin' + CRLF + '  Result := FId;' + CRLF + 'end;' +
    CRLF + CRLF + 'end.' + CRLF, [roIgnoreCase]);
end;

procedure TDLT4e6CyclefixB4DccTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: RAD Studio not installed';
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6b4dcc');
  try
    var Demo: TT4e6F5Demo:= TT4e6F5Demo.Create(FRec, Fx);
    try
      Demo.TestTree('local', CHECK3, NoTOrderType, EditLocal, nil);
      Demo.TestTree('localfor', CHECK3, NoTOrderType, EditLocalFor, nil);
      Demo.TestTree('list', CHECK3, NoTOrderType, EditAddList, nil);
      var FieldTree: string:= Demo.TestTree('plainfield', CHECK3, NoTOrderType, EditAddField, nil);
      Demo.TestTree('plainfieldfree', CHECK3, NoTOrderType, EditPlainFieldFree, nil);
      Demo.TestTree('accessor', CHECK3, NoTOrderType, EditAddField, EditOrdersAccessor);

      var CuP: string:= TPath.Combine(FieldTree, 'Customers.pas');
      var T: string:= TFile.ReadAllText(CuP);
      var T2: string:= T.Replace('FLast  : TOrderBase;', 'FLast  : TOrder;');
      TT4e6F5Demo.SetText(CuP, T2);
      FRec.Add(PC0, T2 <> T);
      var Errs: string;
      var Ok: Boolean:= Demo.Build(TPath.Combine(FieldTree, 'F5Demo.dproj'), Errs);
      FRec.Add(PC1, not Ok, Errs);
    finally
      Demo.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixB4DccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixB4DccTest.TT4e6CyclefixB4DccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixB4DccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixB4DccTest);

end.
