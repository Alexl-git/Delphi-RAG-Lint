unit DLT.V290SavedMap29.Edit;

/// <summary>`codemap edit`: a working copy that grows step by step, the save, and the two pages of the windows; the labels of a dense
/// drawing; a source file in another top folder.</summary>
/// <remarks>Category v290savedmap29. The clicks in a real window are in DLT.V290SavedMap29.Window.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.V290SavedMap29.Common;

type
  /// <summary>The steps of `codemap edit` on a small project.</summary>
  [TestFixture]
  [Category('v290savedmap29')]
  TDLV290CodeMapEditTest = class
  private
    FMaps: TCodeMapFx;
    function Step(const pArgs: array of string; pCode: Integer = 0): string;
    function PageJson(const pPage, pId: string): TJSONValue;
    function PageNodes(const pPage: string): string;
    function IsUnsaved(const pPage: string): Boolean;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>callers, remove, group and note change the page and not the file; save writes the file.</summary>
    [Test] procedure Steps_ChangeTheFileOnlyAtSave;
    /// <summary>The working copy outlives the command; without changes it follows the file.</summary>
    [Test] procedure WorkingCopy_StaysUntilSaved;
    /// <summary>A file that somebody else changed is not overwritten; discard shows that file.</summary>
    [Test] procedure Save_RefusesAForeignChange;
    /// <summary>save-as leaves the old map as it was, and never replaces a map.</summary>
    [Test] procedure SaveAs_LeavesTheOldMap;
    /// <summary>A step that cannot be done: exit 1, the page says why, nothing changes.</summary>
    /// <param name="pStep">The step.</param>
    /// <param name="pName">The name.</param>
    /// <param name="pReason">Part of the reason.</param>
    [Test]
    [TestCase('unknown name', 'add|UOrders.TOrder.Sav|Nearest: UOrders.TOrder.Save', '|')]
    [TestCase('several symbols', 'add|TOrder.Add|name one', '|')]
    [TestCase('kind that does not fit', 'ancestors|UOrders.TOrder.Save|does not fit', '|')]
    [TestCase('node that is not there', 'remove|UBase|not on the map', '|')]
    procedure Refused_SaysWhy(const pStep, pName, pReason: string);
    /// <summary>More than 60 new nodes: none is added.</summary>
    [Test] procedure Limit_AddsNone;
    /// <summary>new makes the map; one that exists is opened, not emptied.</summary>
    [Test] procedure New_NeverEmptiesAMap;
    /// <summary>Command lines that do not fit the step: exit 2 and no page.</summary>
    [Test] procedure Usage_Errors;
    /// <summary>The script may run because the policy names its hash; a note cannot bring another one. The page of `show` has no script.</summary>
    [Test] procedure Page_RunsOnlyItsOwnScript;
    /// <summary>The page with the list names each map, and why one cannot be read.</summary>
    [Test] procedure ListPage_NamesTheMaps;
    /// <summary>Nine routines with a line between almost every two: no label covers another label or a node, each line without words is counted.</summary>
    [Test] procedure Labels_DoNotOverlap;
    /// <summary>A source in another top folder is only named in what is passed on; the page of a window has the way to it.</summary>
    [Test] procedure OtherTopFolder_IsOnlyNamed;
  end;

implementation

uses
  System.Generics.Collections,
  System.Hash,
  System.IOUtils,
  System.NetEncoding,
  System.RegularExpressions,
  System.SysUtils,
  System.Types;

const
  PAGE_FILE = 'page.html';
  MAP_FILE = 'src\_D-RAG\maps\m.dlmap.json';
  DENSE = 9;
  { a label of the page: 11 px letters of a monospaced font, at most 6.6 px wide }
  LETTER = 6.6;
  ASCENT = 9;
  DESCENT = 3;

procedure TDLV290CodeMapEditTest.Setup;
begin
  FMaps:= TCodeMapFx.Create('savedmap29e');
end;

procedure TDLV290CodeMapEditTest.TearDown;
begin
  FreeAndNil(FMaps);
end;

{ Runs `codemap edit m ...` and answers its page. }
function TDLV290CodeMapEditTest.Step(const pArgs: array of string; pCode: Integer): string;
begin
  var Args: TArray<string>:= ['edit', 'm'];
  for var Arg: string in pArgs do Args:= Args + [Arg];
  if TFile.Exists(FMaps.Fx.P(PAGE_FILE)) then TFile.Delete(FMaps.Fx.P(PAGE_FILE));
  var Ran: TC4Res:= FMaps.Map(Args + ['--output', FMaps.Fx.P(PAGE_FILE)]);
  Assert.AreEqual(pCode, Ran.Code, string.Join(' ', Args) + ': ' + Ran.Out);
  Result:= FMaps.Fx.Text(PAGE_FILE);
end;

function TDLV290CodeMapEditTest.PageJson(const pPage, pId: string): TJSONValue;
begin
  var Mark: string:= 'id="' + pId + '">';
  var Start: Integer:= pPage.IndexOf(Mark);
  Assert.IsTrue(Start >= 0, 'no element ' + pId);
  Inc(Start, Mark.Length);
  Result:= TJSONObject.ParseJSONValue(pPage.Substring(Start, pPage.IndexOf('</script>', Start) - Start));
  Assert.IsNotNull(Result, pId);
end;

function TDLV290CodeMapEditTest.PageNodes(const pPage: string): string;
begin
  Result:= '';
  var Data: TJSONValue:= PageJson(pPage, 'codemap-data');
  try
    for var Node: TJSONValue in Data.GetValue<TJSONArray>('nodes') do Result:= Result + (if Result = '' then '' else '|') + Node.GetValue<string>('name');
  finally
    Data.Free;
  end;
end;

function TDLV290CodeMapEditTest.IsUnsaved(const pPage: string): Boolean;
begin
  var Data: TJSONValue:= PageJson(pPage, 'codemap-edit');
  try
    Result:= Data.GetValue<Boolean>('unsaved');
  finally
    Data.Free;
  end;
end;

procedure TDLV290CodeMapEditTest.Steps_ChangeTheFileOnlyAtSave;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save']);
  var Before: string:= FMaps.MapFile('m');
  Assert.IsFalse(IsUnsaved(Step(['--do', 'open'])));
  var Shown: string:= Step(['UOrders.TOrder.Save', '--do', 'callers']);
  Assert.AreEqual('UOrders.TOrder.Add(Integer)|UOrders.TOrder.Save', PageNodes(Shown));
  Assert.IsTrue(IsUnsaved(Shown));
  Assert.Contains(Shown, 'callers of UOrders.TOrder.Save: 1 found, 1 added');
  Assert.Contains(Shown, 'unsaved changes');
  Assert.AreEqual('UBase.TStore.Put|UOrders.TOrder.Add(Integer)|UOrders.TOrder.Save', PageNodes(Step(['UOrders.TOrder.Save', '--do', 'callees'])));
  Step(['UOrders.TOrder.Add(Integer)', '--do', 'remove']);
  Step(['UBase.TStore.Put', '--do', 'group', '--text', 'storage']);
  Step(['UBase.TStore.Put', '--do', 'note', '--text', 'writes <it> & \more']);
  Assert.AreEqual(Before, FMaps.MapFile('m'), 'not saved yet');
  Shown:= Step(['--do', 'save']);
  Assert.IsFalse(IsUnsaved(Shown));
  Assert.AreEqual('UBase.TStore.Put|UOrders.TOrder.Save', FMaps.Nodes('m'));
  Assert.Contains(FMaps.MapFile('m'), '"group": "storage"');
  Assert.Contains(FMaps.MapFile('m'), '"note": "writes <it> & \\more"');
  Step(['UBase.TStore.Put', '--do', 'ungroup']);
  Step(['UBase.TStore.Put', '--do', 'note']);
  Step(['--do', 'save']);
  Assert.DoesNotContain(FMaps.MapFile('m'), 'storage');
  Assert.DoesNotContain(FMaps.MapFile('m'), '"note"');
end;

procedure TDLV290CodeMapEditTest.WorkingCopy_StaysUntilSaved;
begin
  FMaps.Done(['new', 'm']);
  Step(['UBase', '--do', 'add']);
  Assert.AreEqual('UBase', PageNodes(Step(['--do', 'open'])), 'opened again');
  Assert.AreEqual('', FMaps.Nodes('m'));
  Assert.AreEqual('', PageNodes(Step(['--do', 'discard'])));
  FMaps.Done(['add', 'm', 'UOrders']);
  Assert.AreEqual('UOrders', PageNodes(Step(['--do', 'open'])), 'without changes it follows the file');
end;

procedure TDLV290CodeMapEditTest.Save_RefusesAForeignChange;
begin
  FMaps.Done(['new', 'm']);
  Step(['UBase', '--do', 'add']);
  FMaps.Done(['add', 'm', 'UOrders']);
  var Foreign: string:= FMaps.MapFile('m');
  Assert.Contains(Step(['--do', 'save'], 1), 'changed by somebody else');
  Assert.AreEqual(Foreign, FMaps.MapFile('m'));
  Assert.AreEqual('UBase', PageNodes(Step(['--do', 'open'])), 'the own work is not lost');
  Assert.AreEqual('UOrders', PageNodes(Step(['--do', 'discard'])));
  Step(['UBase', '--do', 'add']);
  Step(['--do', 'save']);
  Assert.AreEqual('UBase|UOrders', FMaps.Nodes('m'), 'control: now it is saved');
end;

procedure TDLV290CodeMapEditTest.SaveAs_LeavesTheOldMap;
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['new', 'other']);
  Step(['UBase', '--do', 'add']);
  Assert.Contains(Step(['--do', 'save-as', '--text', 'other'], 1), 'there is a map of that name already');
  Assert.Contains(Step(['--do', 'save-as', '--text', 'a*b'], 1), 'is no name for a map');
  Assert.AreEqual('', FMaps.Nodes('other'));
  var Shown: string:= Step(['--do', 'save-as', '--text', 'third']);
  Assert.Contains(Shown, '<h1>Map third</h1>');
  Assert.Contains(Shown, '"map": "third"');
  Assert.AreEqual('UBase', FMaps.Nodes('third'));
  Assert.AreEqual('', FMaps.Nodes('m'));
  Shown:= Step(['--do', 'open']);
  Assert.AreEqual('', PageNodes(Shown));
  Assert.IsFalse(IsUnsaved(Shown), 'the old map has no changes any more');
end;

procedure TDLV290CodeMapEditTest.Refused_SaysWhy(const pStep, pName, pReason: string);
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UOrders.TOrder.Save']);
  var Shown: string:= Step([pName, '--do', pStep], 1);
  Assert.IsTrue(TRegEx.IsMatch(Shown, '<p id="said" role="status" class="bad">[^<]*' + TRegEx.Escape(pReason)), Shown.Substring(Shown.IndexOf('id="said"'), 300));
  Assert.AreEqual('UOrders.TOrder.Save', PageNodes(Shown));
  Assert.IsFalse(IsUnsaved(Shown));
end;

procedure TDLV290CodeMapEditTest.Limit_AddsNone;
begin
  var Heads: string:= '';
  var Bodies: string:= '';
  for var I: Integer:= 1 to 61 do
  begin
    Heads:= Heads + Format('procedure P%d;'#10, [I]);
    Bodies:= Bodies + Format('procedure P%d;'#10'begin'#10'  Target;'#10'end;'#10, [I]);
  end;
  FMaps.Fx.Put('src\UMany.pas', 'unit UMany;'#10'interface'#10'procedure Target;'#10 + Heads + 'implementation'#10'procedure Target;'#10'begin'#10'end;'#10 + Bodies + 'end.'#10);
  FMaps.Reindex;
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UMany.Target']);
  Assert.Contains(Step(['UMany.Target', '--do', 'callers'], 1), '61 are not on the map yet, and one step adds at most 60');
  Assert.AreEqual('UMany.Target', PageNodes(Step(['--do', 'open'])));
  Step(['UMany.P7', '--do', 'add']);
  Assert.Contains(Step(['UMany.Target', '--do', 'callers']), '61 found, 60 added', 'control: 60 are taken');
end;

procedure TDLV290CodeMapEditTest.New_NeverEmptiesAMap;
begin
  var Shown: string:= Step(['--do', 'new']);
  Assert.AreEqual('', PageNodes(Shown));
  Assert.AreEqual('', FMaps.Nodes('m'), 'the map is there');
  FMaps.Done(['add', 'm', 'UBase']);
  Shown:= Step(['--do', 'new'], 1);
  Assert.Contains(Shown, 'There is a map of that name already');
  Assert.AreEqual('UBase', PageNodes(Shown));
  Assert.AreEqual('UBase', FMaps.Nodes('m'));
end;

procedure TDLV290CodeMapEditTest.Usage_Errors;
begin
  FMaps.Done(['new', 'm']);
  var Page: string:= FMaps.Fx.P(PAGE_FILE);
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', '--output', Page]).Code, 'no step');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', '--do', 'draw', '--output', Page]).Code, 'unknown step');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', '--do', 'open']).Code, 'no --output');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', '--do', 'add', '--output', Page]).Code, 'no name');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', 'UBase', '--do', 'save', '--output', Page]).Code, 'a name too many');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', 'UBase', '--do', 'group', '--output', Page]).Code, 'no group');
  Assert.AreEqual(2, FMaps.Map(['edit', 'm', 'UBase', '--do', 'add', '--text', 'x', '--output', Page]).Code, 'a text too many');
  Assert.AreEqual(2, FMaps.Map(['edit', 'none', '--do', 'open', '--output', Page]).Code, 'no such map');
  Assert.AreEqual(2, FMaps.Map(['show', 'm', '--do', 'open']).Code, '--do belongs to edit');
  Assert.IsFalse(TFile.Exists(Page));
end;

procedure TDLV290CodeMapEditTest.Page_RunsOnlyItsOwnScript;
const
  EVIL = '</script><script>alert(1)</script><img src=x onerror=alert(2)>';
begin
  FMaps.Done(['new', 'm']);
  FMaps.Done(['add', 'm', 'UBase', '--group', EVIL]);
  FMaps.Done(['note', 'm', 'UBase', '--text', EVIL]);
  var Shown: string:= Step(['--do', 'open']);
  Assert.AreEqual(1, C4Cnt(Shown, '<script>'), 'one script');
  Assert.AreEqual(3, C4Cnt(Shown, '</script>'), 'the script and two elements with data');
  Assert.DoesNotContain(Shown, '<img');
  Assert.IsFalse(TRegEx.IsMatch(Shown, '[^\x00-\x7F]'), '7-bit');
  var Start: Integer:= Shown.IndexOf('<script>') + Length('<script>');
  var Script: string:= Shown.Substring(Start, Shown.IndexOf('</script>', Start) - Start).Replace(#13, '');
  Assert.Contains(Shown, 'script-src ''sha256-' + TNetEncoding.Base64.EncodeBytesToString(THashSHA2.GetHashBytes(Script)) + '''');
  Assert.Contains(Shown, 'id="menu"');
  Assert.Contains(Shown, 'This page is read only here');
  var Plain: string:= FMaps.Done(['show', 'm', '--html']);
  Assert.DoesNotContain(Plain, '<script>');
  Assert.DoesNotContain(Plain, 'script-src');
  Assert.Contains(Plain, 'This page is read only.');
end;

procedure TDLV290CodeMapEditTest.ListPage_NamesTheMaps;
begin
  FMaps.Done(['new', 'orders', '--text', 'a <b> note']);
  FMaps.Done(['add', 'orders', 'UBase', 'UOrders']);
  TFile.WriteAllText(FMaps.Fx.P(MAP_FILE), '{}');
  FMaps.Done(['list', '--html', '--output', FMaps.Fx.P(PAGE_FILE)]);
  var Shown: string:= FMaps.Fx.Text(PAGE_FILE);
  Assert.Contains(Shown, 'data-name="orders">orders</button></td><td>2</td><td>a &#60;b&#62; note</td>');
  Assert.Contains(Shown, '<td>m</td><td></td><td class="bad">');
  Assert.AreEqual(1, C4Cnt(Shown, 'class="open"'), 'the bad map has no button');
  Assert.AreEqual(2, FMaps.Map(['list', '--json', '--output', FMaps.Fx.P('x')]).Code, '--output goes with --html');
end;

function Number(const pMatch: TMatch; pGroup: Integer): Integer;
begin
  Result:= pMatch.Groups[pGroup].Value.ToInteger;
end;

procedure TDLV290CodeMapEditTest.Labels_DoNotOverlap;
begin
  var Heads: string:= '';
  var Bodies: string:= '';
  var Args: TArray<string>:= ['add', 'm'];
  for var I: Integer:= 1 to DENSE do
  begin
    Args:= Args + [Format('UDense.P%d', [I])];
    Heads:= Heads + Format('procedure P%d;'#10, [I]);
    Bodies:= Bodies + Format('procedure P%d;'#10'begin'#10, [I]);
    for var Other: Integer:= 1 to DENSE do
      if (Other <> I) and ((Other + I) mod 3 <> 0) then Bodies:= Bodies + Format('  P%d;'#10, [Other]);
    Bodies:= Bodies + 'end;'#10;
  end;
  FMaps.Fx.Put('src\UDense.pas', 'unit UDense;'#10'interface'#10 + Heads + 'implementation'#10 + Bodies + 'end.'#10);
  FMaps.Reindex;
  FMaps.Done(['new', 'm']);
  FMaps.Done(Args);
  var Shown: string:= FMaps.Done(['show', 'm', '--html']);
  var Taken: TList<TRect>:= TList<TRect>.Create;
  try
    for var Box: TMatch in TRegEx.Matches(Shown, '<rect x="(-?\d+)" y="(-?\d+)" width="(\d+)" height="(\d+)"') do
      Taken.Add(TRect.Create(TPoint.Create(Number(Box, 1), Number(Box, 2)), Number(Box, 3), Number(Box, 4)));
    Assert.AreEqual(DENSE, Integer(Taken.Count));
    var Labels: Integer:= 0;
    for var Text: TMatch in TRegEx.Matches(Shown, '<text class="l" x="(-?\d+)" y="(-?\d+)">([^<]*)</text>') do
    begin
      var Half: Integer:= Round(Text.Groups[3].Length * LETTER / 2);
      var Place: TRect:= TRect.Create(Number(Text, 1) - Half, Number(Text, 2) - ASCENT, Number(Text, 1) + Half, Number(Text, 2) + DESCENT);
      Assert.IsTrue((Place.Left >= 0) and (Place.Top >= 0), 'inside the drawing');
      for var Other: TRect in Taken do
        Assert.IsFalse(Place.IntersectsWith(Other), Format('label at %d,%d covers %d,%d', [Place.Left, Place.Top, Other.Left, Other.Top]));
      Taken.Add(Place);
      Inc(Labels);
    end;
    var Lines: Integer:= C4Cnt(Shown, 'marker-end=');
    Assert.IsTrue(Lines > 40, Format('a dense map: %d lines', [Lines]));
    Assert.IsTrue(Labels > Lines div 2, Format('%d of %d lines have words', [Labels, Lines]));
    Assert.AreEqual(Lines, C4Cnt(Shown, '<title>calls'), 'every line has its words under the mouse');
    if Labels < Lines then Assert.Contains(Shown, Format('%d lines have no words', [Lines - Labels]));
  finally
    Taken.Free;
  end;
end;

procedure TDLV290CodeMapEditTest.OtherTopFolder_IsOnlyNamed;

  function Top(const pPath: string): string;
  begin
    Result:= pPath.Substring(0, pPath.IndexOf('\', Length('C:\')) + 1).ToLower;
  end;

begin
  { two places every user can write to; one of them is in another top folder than the project }
  var Away: string:= GetEnvironmentVariable('ProgramData');
  if Top(Away + '\') = Top(FMaps.Fx.Work) then Away:= GetEnvironmentVariable('PUBLIC');
  Assert.AreNotEqual(Top(FMaps.Fx.Work), Top(Away + '\'), 'another top folder');
  Away:= TPath.Combine(Away, 'dltester-savedmap29-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(Away);
  try
    TFile.WriteAllText(TPath.Combine(Away, 'UFar.pas'), 'unit UFar;'#13#10'interface'#13#10'type'#13#10'  TFar = class'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10);
    var Ran: TC4Res:= FMaps.Fx.Index(Away, FMaps.Db);
    Assert.AreEqual(0, Ran.Code, Ran.Out);
    FMaps.Done(['new', 'm']);
    FMaps.Done(['add', 'm', 'UFar.TFar', 'UOrders.TOrder']);
    var Folder: string:= ExtractFileName(Away);
    for var Format: string in ['--json', '--dot', '--html'] do Assert.DoesNotContain(FMaps.Done(['show', 'm', Format]), Folder, Format);
    var Data: string:= FMaps.Done(['show', 'm', '--json']);
    Assert.Contains(Data, '"file": "UFar.pas"');
    Assert.Contains(Data, '"file": "UOrders.pas"', 'control: a file of the project');
    Assert.DoesNotContain(Data, '../');
    Assert.DoesNotContain(FMaps.Done(['show', 'm']), Folder);
    Assert.Contains(Step(['--do', 'open']), Folder, 'the page of a window knows the way: a double click opens the source');
  finally
    TDirectory.Delete(Away, True);
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV290CodeMapEditTest);

end.
