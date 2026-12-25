unit DLT.V280border28.ValueUses;

/// <summary>The table value_uses: what each name is read for.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V280border28.Fixture;

type
  /// <summary>Asks the indexes of the fixture with `sql`.</summary>
  [TestFixture]
  [Category('v280border28')]
  TDLTV280Border28ValueUsesTest = class
  strict private
    FFx: TBorderFx;
    function UsesOf(const pDb, pName: string): string;
    procedure Check(const pDb, pName, pExpected: string);
  public
    /// <summary>Builds the programs.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes them.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>An argument, alone, in parentheses, inside Ord and in both branches of an if expression, with the called name as its site.</summary>
    [Test] procedure Argument;
    /// <summary>The right side of an assignment, written with its type, with the field that receives it.</summary>
    [Test] procedure Assigned;
    /// <summary>A case label and the two ends of a range.</summary>
    [Test] procedure CaseLabels;
    /// <summary>`=` and the elements of the set after `in`.</summary>
    [Test] procedure Compared;
    /// <summary>With a routine beside it both have the same site; beside an anonymous method the row says so.</summary>
    [Test] procedure Handlers;
    /// <summary>An attribute's argument has the declaration as its site, a table's value its record.</summary>
    [Test] procedure AttributeAndTable;
    /// <summary>An index of the file again: same rows; the file without the lines: rows gone.</summary>
    [Test] procedure Reindex_Follows;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON;

const
  { ordinals of TValueUse }
  USE_NAMES: array[0..10] of string = ('none', 'argument', 'handler-argument', 'assigned', 'case', 'first', 'last', 'compared', 'index', 'attribute', 'table');

procedure TDLTV280Border28ValueUsesTest.SetupFixture;
begin
  FFx:= TBorderFx.Create;
end;

procedure TDLTV280Border28ValueUsesTest.TearDownFixture;
begin
  FFx.Free;
end;

{ "<use> <word at the site>" of each row of the name, in source order. }
function TDLTV280Border28ValueUsesTest.UsesOf(const pDb, pName: string): string;
begin
  Result:= '';
  FFx.OutOnly:= True;
  var Answer:= FFx.Run(['sql', '--db', FFx.P(pDb), '--json', '--query', Format('SELECT DISTINCT u.line, u.col, u.use_kind, u.site_line, u.site_col, f.path FROM value_uses u ' +
    'JOIN files f ON f.id = u.file_id JOIN refs r ON r.file_id = u.file_id AND r.start_line = u.line AND r.start_col = u.col WHERE r.name_text = ''%s'' ORDER BY f.path, u.line, u.col', [pName])]);
  FFx.OutOnly:= False;
  Assert.AreEqual(0, Answer.Code, Answer.Out);
  var Json:= TJSONObject.ParseJSONValue(Answer.Out);
  try
    for var Row in TJSONArray(Json.FindValue('rows')) do
    begin
      var Cells:= TJSONArray(Row);
      var Site:= '';
      if Cells[3].AsType<Integer> > 0 then
      begin
        var Line:= TFile.ReadAllLines(Cells[5].Value)[Cells[3].AsType<Integer> - 1];
        for var I:= Cells[4].AsType<Integer> to Line.Length do
          if CharInSet(Line[I], ['A'..'Z', 'a'..'z', '0'..'9', '_', '=', '(']) and ((Site = '') or not CharInSet(Line[I], ['(', '='])) then
            Site:= Site + Line[I]
          else
            Break;
      end;
      Result:= Result + Format('%s %s;', [USE_NAMES[Cells[2].AsType<Integer>], Site]);
    end;
  finally
    Json.Free;
  end;
end;

procedure TDLTV280Border28ValueUsesTest.Check(const pDb, pName, pExpected: string);
begin
  Assert.AreEqual(pExpected, UsesOf(pDb, pName), pName);
end;

procedure TDLTV280Border28ValueUsesTest.Argument;
begin
  Check('Client.sqlite', 'cmdLoad', 'argument Send;');
  Check('Client.sqlite', 'cmdSet', 'argument Send;');
  Check('Client.sqlite', 'cmdPing', 'argument Send;');
  Check('Client.sqlite', 'cmdMiddle', 'argument Send;');
  Check('Client.sqlite', 'cmdCast', 'argument SendByte;');
end;

procedure TDLTV280Border28ValueUsesTest.Assigned;
begin
  Check('Client.sqlite', 'cmdSave', 'assigned Command;');
end;

procedure TDLTV280Border28ValueUsesTest.CaseLabels;
begin
  Check('Server.sqlite', 'cmdLoad', 'case ;');
  Check('Server.sqlite', 'cmdSave', 'first ;');
  Check('Server.sqlite', 'cmdDrop', 'last ;');
end;

procedure TDLTV280Border28ValueUsesTest.Compared;
begin
  Check('Server.sqlite', 'cmdPing', 'compared =;');
  Check('Server.sqlite', 'cmdSet', 'compared in;');
  Check('Server.sqlite', 'cmdCast', 'compared in;');
end;

procedure TDLTV280Border28ValueUsesTest.Handlers;
begin
  Check('Server.sqlite', 'cmdMapped', 'argument Add;');
  Check('Server.sqlite', 'DoMapped', 'argument Add;');
  Check('Server.sqlite', 'cmdAnon', 'handler-argument AddAny;');
end;

procedure TDLTV280Border28ValueUsesTest.AttributeAndTable;
begin
  Check('Server.sqlite', 'cmdAttr', 'attribute DoAttr;');
  Check('Server.sqlite', 'cmdTable', 'table (Command;');
  Check('Server.sqlite', 'DoTable', 'table (Command;');
end;

procedure TDLTV280Border28ValueUsesTest.Reindex_Follows;
begin
  var Before:= FFx.Text('client\uClient.pas');
  FFx.Put('client\uClient.pas', #10 + Before.Replace('  Channel.Send(cmdAttr, '''');', ''));
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('client\Client.dpr'), '--db', FFx.P('Client.sqlite')]).Code);
  Check('Client.sqlite', 'cmdAttr', '');
  Check('Client.sqlite', 'cmdLoad', 'argument Send;');
  FFx.Put('client\uClient.pas', Before);
  Assert.AreEqual(0, FFx.Run(['index', '--project', FFx.P('client\Client.dpr'), '--db', FFx.P('Client.sqlite')]).Code);
  Check('Client.sqlite', 'cmdAttr', 'argument Send;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280Border28ValueUsesTest);

end.