unit DLT.V312links.Calls;

/// <summary>2.12 LINKS312: which overload a call names when the types of its arguments prove one, and members behind the
/// types that generic classes declare inside.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One index per fixture folder; every check reads one row of it.</summary>
  [TestFixture]
  [Category('v312links')]
  TDLTV312linksCallsTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckFolder(AFx: TC4Fx; const AFolder: string; const ARows: TArray<string>);
  public
    /// <summary>Indexes the fixtures and records all checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V312linksCallsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils;

const
  FIXTURES  = 'tests\dltester\areas\v312links\fixtures\';
  SHOWN_OUT = 7000;   { characters of the tool output in a failure message }

  { check id = unit, line and name of a reference, then the line of the declaration it is bound to, ? for a choice that
    is not proven, - for none }
  CT_NESTED: TArray<string> = [
    'nested-alias-of-generic-nested=Lists 55 LeftMost Lists.TWalk.TNode.LeftMost 21',
    'nested-field-of-generic-nested=Lists 56 Value Lists.TWalk.TNode.Value 20',
    'nested-cast=Lists 57 LeftMost Lists.TWalk.TNode.LeftMost 21',
    'nested-pointer-to-alias=Lists 58 Turn Shapes.TMoves.TItem.Turn 20',
    'nested-cast-pointer-to-alias=Lists 59 Turn Shapes.TMoves.TItem.Turn 20',
    'cast-plain-beside-generic=Lists 60 CountOf Shapes.ICounted.CountOf 7',
    'cast-generic-beside-plain=Lists 61 FirstOf Lists.ICounted.FirstOf 12',
    'nested-hides-unit-type=Lists 62 Wrong - 0'];

function IdsOf(const ARows: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var Row: string in ARows do Result:= Result + [Row.Split(['='])[0]];
end;

{ ARows: id=what must stand between [ and ] in the list of references. }
procedure TDLTV312linksCallsTest.CheckFolder(AFx: TC4Fx; const AFolder: string; const ARows: TArray<string>);
begin
  AFx.CopyFixture(FIXTURES + AFolder, AFolder);
  AFx.Run(['index', AFx.P(AFolder), '--db', AFx.P(AFolder + '.sqlite'), '--deep']);
  var Answer: string:= AFx.Run(['sql', '--db', AFx.P(AFolder + '.sqlite'), '--limit', '0', '--query',
    'SELECT ''['' || replace(replace(f.path, ''' + AFx.P(AFolder) + '\'', ''''), ''.pas'', '''') || '' '' || r.start_line || '' '' || r.name_text || '' '' || ' +
    'COALESCE(s.qualified_name, ''-'') || '' '' || COALESCE(s.start_line, 0) || CASE c.confidence WHEN ''ambiguous'' THEN '' ?'' ELSE '''' END || '']'' AS r ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN call_edges c ON c.ref_id = r.id LEFT JOIN symbols s ON s.id = COALESCE(c.target_symbol_id, r.symbol_id)']).Out;
  for var Row: string in ARows do
  begin
    var Parts: TArray<string>:= Row.Split(['='], 2);
    FRec.Add(Parts[0], Answer.Contains('[' + Parts[1] + ']'), 'wanted [' + Parts[1] + '] in ' + Copy(Answer, 1, SHOWN_OUT));
  end;
end;

procedure TDLTV312linksCallsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v312linkscalls');
  try
    CheckFolder(Fx, 'nested', CT_NESTED);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV312linksCallsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV312linksCallsTest.V312linksCallsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V312linksCallsCheck', IdsOf(CT_NESTED));
  TDUnitX.RegisterTestFixture(TDLTV312linksCallsTest);

end.