unit DLT.V315suggest.Rule;

/// <summary>2.15: the rule of `repo suggest-by-name`: when a value of a column of the same name is offered, when it is only shown, and
/// what is no evidence.</summary>
/// <remarks>In-process, no repository. Spec: docs\wiki\repo-suggest-by-name.md. Category v315suggest.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.FieldRepo.NameSuggest;

type
  /// <summary>DRagLint.FieldRepo.NameSuggest.NameSuggestions and SelectNameRows.</summary>
  [TestFixture]
  [Category('v315suggest')]
  TDLV315SuggestRuleTest = class
  strict private
    FColumns: TArray<TNsColumn>;
    procedure Add(const pTable, pField, pType, pCaption: string; pWidth: Integer = 0);
    function Rows(pProp: TNsProp): string;
  public
    /// <summary>The column NEWTAB.OPERID of type 8 without a caption and a width.</summary>
    [Setup] procedure Setup;
    /// <summary>Two tables with the same type agree: one offered row with both tables.</summary>
    [Test] procedure R1_TwoAgree;
    /// <summary>One table only: shown, not offered.</summary>
    [Test] procedure R2_OneTable;
    /// <summary>Two agree and a third differs: every value is shown with its tables, the most common first, none is offered.</summary>
    [Test] procedure R3_OneDiffers;
    /// <summary>Tables with another type do not make an offer; a caption that differs there prevents one, a width does not.</summary>
    [Test] procedure R4_AnotherType;
    /// <summary>A text of another length is another type.</summary>
    [Test] procedure R5_UnknownType;
    /// <summary>No evidence: no caption, the column name in any case, a placeholder, N/A, a width of 0, a view.</summary>
    [Test] procedure R6_NoEvidence;
    /// <summary>`#` and letters outside ASCII are captions.</summary>
    [Test] procedure R7_ShortAndForeignCaptions;
    /// <summary>A column that has a value gets no row, a caption that differs from the column name only in case included; one that is the
    /// column name does.</summary>
    [Test] procedure R8_WhoGetsARow;
    /// <summary>A property somebody decided gets no row, the other one still does.</summary>
    [Test] procedure R9_Decided;
    /// <summary>The filters choose what is filled, never the evidence; ids count from 1 in the filtered plan.</summary>
    [Test] procedure F1_Filters;
    /// <summary>The plan id changes with the evidence, not with the order of the columns.</summary>
    [Test] procedure F2_PlanId;
    /// <summary>`all` chooses the offered values only; a value that is only shown is chosen by its id.</summary>
    [Test] procedure S1_All;
    /// <summary>Two values for one column are refused, and so are an id of another plan and a file without a plan line.</summary>
    [Test] procedure S2_Refused;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.ChangeSet;

const
  INT_TYPE = '8/0/0/0';
  OTHER_TYPE = '37/0/0/10';

procedure TDLV315SuggestRuleTest.Setup;
begin
  FColumns := nil;
  Add('NEWTAB', 'OPERID', INT_TYPE, '');
end;

procedure TDLV315SuggestRuleTest.Add(const pTable, pField, pType, pCaption: string; pWidth: Integer);
var
  VColumn: TNsColumn;
begin
  VColumn := Default(TNsColumn);
  VColumn.TableName := pTable;
  VColumn.FieldName := pField;
  VColumn.TypeKey := pType;
  VColumn.Caption := pCaption;
  VColumn.Width := pWidth;
  FColumns := FColumns + [VColumn];
end;

{ The rows of one property: `TABLE.FIELD=value:tables/tables of another type`, a star for an offer. }
function TDLV315SuggestRuleTest.Rows(pProp: TNsProp): string;
var
  VRow: TNsRow;
begin
  Result := '';
  for VRow in NameSuggestions(FColumns, Default(TNsFilter)) do
    if VRow.Prop = pProp then
      Result := Result + (if Result = '' then '' else ' ') + (if VRow.Offer then '*' else '') + VRow.TableName + '.' + VRow.FieldName + '=' +
        VRow.Value + ':' + string.Join(',', VRow.Tables) + '/' + string.Join(',', VRow.OtherTypeTables);
end;

procedure TDLV315SuggestRuleTest.R1_TwoAgree;
begin
  Add('PARTS', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('ORDERS', 'operid', INT_TYPE, 'Operator', 12);
  Assert.AreEqual('*NEWTAB.OPERID=Operator:ORDERS,PARTS/', Rows(nspCaption));
  Assert.AreEqual('*NEWTAB.OPERID=12:ORDERS,PARTS/', Rows(nspWidth));
  Assert.AreEqual('offered: 2 tables agree: ORDERS, PARTS', NameSuggestions(FColumns, Default(TNsFilter))[0].Note);
end;

procedure TDLV315SuggestRuleTest.R2_OneTable;
begin
  Add('ORDERS', 'OPERID', INT_TYPE, 'Operator', 12);
  Assert.AreEqual('NEWTAB.OPERID=Operator:ORDERS/', Rows(nspCaption));
  Assert.AreEqual('NEWTAB.OPERID=12:ORDERS/', Rows(nspWidth));
  Assert.AreEqual('only shown: in ORDERS', NameSuggestions(FColumns, Default(TNsFilter))[0].Note);
end;

procedure TDLV315SuggestRuleTest.R3_OneDiffers;
begin
  Add('ORDERS', 'OPERID', INT_TYPE, 'By', 9);
  Add('PARTS', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('TOOLS', 'OPERID', INT_TYPE, 'Operator', 12);
  Assert.AreEqual('NEWTAB.OPERID=Operator:PARTS,TOOLS/ NEWTAB.OPERID=By:ORDERS/', Rows(nspCaption));
  Assert.AreEqual('NEWTAB.OPERID=12:PARTS,TOOLS/ NEWTAB.OPERID=9:ORDERS/', Rows(nspWidth));
end;

procedure TDLV315SuggestRuleTest.R4_AnotherType;
begin
  Add('ORDERS', 'OPERID', OTHER_TYPE, 'Operator', 30);
  Add('PARTS', 'OPERID', OTHER_TYPE, 'Operator', 30);
  Assert.AreEqual('NEWTAB.OPERID=Operator:/ORDERS,PARTS', Rows(nspCaption), 'no offer from another type');
  Add('TOOLS', 'OPERID', INT_TYPE, 'By', 12);
  Add('USERS', 'OPERID', INT_TYPE, 'By', 12);
  Assert.AreEqual('NEWTAB.OPERID=By:TOOLS,USERS/ NEWTAB.OPERID=Operator:/ORDERS,PARTS', Rows(nspCaption));
  Assert.AreEqual('*NEWTAB.OPERID=12:TOOLS,USERS/', Rows(nspWidth));
end;

procedure TDLV315SuggestRuleTest.R5_UnknownType;
begin
  FColumns[0].TypeKey := '';
  Add('ORDERS', 'OPERID', '', 'Operator');
  Add('PARTS', 'OPERID', '', 'Operator');
  Assert.AreEqual('NEWTAB.OPERID=Operator:/ORDERS,PARTS', Rows(nspCaption), 'two unknown types are not one type');
end;

procedure TDLV315SuggestRuleTest.R6_NoEvidence;
begin
  Add('T1', 'OPERID', INT_TYPE, '');
  FColumns[1].Decided := [nspCaption, nspWidth];
  Add('T2', 'OPERID', INT_TYPE, 'OperID');
  Add('T3', 'OPERID', INT_TYPE, 'ZZ');
  Add('T4', 'OPERID', INT_TYPE, ', N/A');
  Add('T5', 'OPERID', INT_TYPE, 'Label12');
  Add('V1', 'OPERID', INT_TYPE, 'Operator', 12);
  FColumns[High(FColumns)].IsView := True;
  Assert.AreEqual('', Rows(nspCaption));
  Assert.AreEqual('', Rows(nspWidth));
end;

procedure TDLV315SuggestRuleTest.R7_ShortAndForeignCaptions;
begin
  Add('T1', 'OPERID', INT_TYPE, '#');
  Add('T2', 'OPERID', INT_TYPE, '#');
  Assert.AreEqual('*NEWTAB.OPERID=#:T1,T2/', Rows(nspCaption));
  FColumns[1].Caption := #$041E#$043F;
  FColumns[2].Caption := #$041E#$043F;
  Assert.AreEqual('*NEWTAB.OPERID='#$041E#$043F':T1,T2/', Rows(nspCaption));
end;

procedure TDLV315SuggestRuleTest.R8_WhoGetsARow;
begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T2', 'OPERID', INT_TYPE, 'Operator', 12);
  FColumns[0].Caption := 'OPERID';
  Assert.AreEqual('*NEWTAB.OPERID=Operator:T1,T2/', Rows(nspCaption), 'the column name is no caption');
  Assert.AreEqual('OPERID', NameSuggestions(FColumns, Default(TNsFilter))[0].OldValue);
  FColumns[0].Caption := 'OperID';
  Assert.AreEqual('', Rows(nspCaption), 'somebody wrote it');
  FColumns[0].Caption := 'By';
  FColumns[0].Width := 5;
  Assert.AreEqual<Integer>(0, Length(NameSuggestions(FColumns, Default(TNsFilter))));
end;

procedure TDLV315SuggestRuleTest.R9_Decided;
begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T2', 'OPERID', INT_TYPE, 'Operator', 12);
  FColumns[0].Decided := [nspCaption];
  Assert.AreEqual('', Rows(nspCaption));
  Assert.AreEqual('*NEWTAB.OPERID=12:T1,T2/', Rows(nspWidth));
end;

procedure TDLV315SuggestRuleTest.F1_Filters;
var
  VFilter: TNsFilter;
  VRows: TArray<TNsRow>;
begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T2', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T1', 'NOTE', OTHER_TYPE, 'Remark', 40);
  Add('ALPHA', 'NOTE', OTHER_TYPE, '');
  Add('ALPHA', 'OPERID', INT_TYPE, '');
  Assert.AreEqual<Integer>(6, Length(NameSuggestions(FColumns, Default(TNsFilter))));
  VFilter := Default(TNsFilter);
  VFilter.Tables := ['newtab'];
  VRows := NameSuggestions(FColumns, VFilter);
  Assert.AreEqual<Integer>(2, Length(VRows));
  Assert.AreEqual<Integer>(1, VRows[0].Id);
  Assert.AreEqual('T1,T2', string.Join(',', VRows[0].Tables));
  VFilter := Default(TNsFilter);
  VFilter.Fields := ['note'];
  Assert.AreEqual<Integer>(2, Length(NameSuggestions(FColumns, VFilter)));
  VFilter := Default(TNsFilter);
  VFilter.OffersOnly := True;
  Assert.AreEqual<Integer>(4, Length(NameSuggestions(FColumns, VFilter)));
end;

procedure TDLV315SuggestRuleTest.F2_PlanId;
var
  VFirst: string;
  VColumn: TNsColumn;
begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator');
  Add('T2', 'OPERID', INT_TYPE, 'Operator');
  VFirst := NameSuggestPlanId(NameSuggestions(FColumns, Default(TNsFilter)));
  VColumn := FColumns[0];
  FColumns[0] := FColumns[2];
  FColumns[2] := VColumn;
  Assert.AreEqual(VFirst, NameSuggestPlanId(NameSuggestions(FColumns, Default(TNsFilter))));
  Add('T3', 'OPERID', INT_TYPE, 'Operator');
  Assert.AreNotEqual(VFirst, NameSuggestPlanId(NameSuggestions(FColumns, Default(TNsFilter))));
end;

procedure TDLV315SuggestRuleTest.S1_All;
var
  VRows, VChosen: TArray<TNsRow>;
begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T2', 'OPERID', INT_TYPE, 'Operator');
  VRows := NameSuggestions(FColumns, Default(TNsFilter)); // 1 NEWTAB caption offered, 2 NEWTAB width shown, 3 T2 width shown
  Assert.AreEqual<Integer>(3, Length(VRows));
  VChosen := SelectNameRows(VRows, 'x', ['# plan x', 'all']);
  Assert.AreEqual<Integer>(1, Length(VChosen));
  Assert.AreEqual('Operator', VChosen[0].Value);
  VChosen := SelectNameRows(VRows, 'x', ['# plan x', '3', 'all']);
  Assert.AreEqual<Integer>(2, Length(VChosen));
  Assert.AreEqual('T2|OPERID|DISPLAY_WIDTH', VChosen[1].Choice);
end;

procedure TDLV315SuggestRuleTest.S2_Refused;
var
  VRows: TArray<TNsRow>;

  procedure Refused(const pLines: TArray<string>; const pWhy: string);
  var
    VText: string;
  begin
    VText := '';
    try
      SelectNameRows(VRows, 'x', pLines);
    except
      on E: EFrChangeSetError do
        VText := E.Message;
    end;
    Assert.Contains(VText, pWhy);
  end;

begin
  Add('T1', 'OPERID', INT_TYPE, 'Operator', 12);
  Add('T2', 'OPERID', INT_TYPE, 'By', 12);
  VRows := NameSuggestions(FColumns, Default(TNsFilter));
  Refused(['# plan x', '1', '2'], 'changes 1 and 2 are two values for NEWTAB|OPERID|DISPLAY_LABEL');
  Refused(['# plan y', '1'], 'the plan is now x');
  Refused(['1'], 'no line');
  Refused(['# plan x', '99'], 'unknown change id 99');
  Refused(['# plan x', 'one'], 'not a change id');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315SuggestRuleTest);

end.
