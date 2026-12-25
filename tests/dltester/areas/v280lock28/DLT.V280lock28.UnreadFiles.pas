unit DLT.V280lock28.UnreadFiles;

/// <summary>2.8 LOCK28: the plugin takes the files that the engine could not read out of every JSON answer and tells its hook; the
/// history of DL Console is never overwritten when it could not be read.</summary>
/// <remarks>Category v280lock28.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>WithoutUnreadFiles, JsonRunOutput and LoadHistory.</summary>
  [TestFixture]
  [Category('v280lock28')]
  TDLV280UnreadFilesTest = class
  public
    /// <summary>A notice row of an array goes, the other rows stay, path and reason are reported.</summary>
    [Test] procedure ArrayLosesTheRow;
    /// <summary>The member unreadable_files of an object goes, the other members stay.</summary>
    [Test] procedure ObjectLosesTheMember;
    /// <summary>Text before the document stays; an answer without such rows comes back byte for byte.</summary>
    [Test] procedure OtherTextStays;
    /// <summary>JsonRunOutput tells the hook each file once.</summary>
    [Test] procedure HookIsTold;
    /// <summary>A held history raises, a damaged one raises, a missing one is empty.</summary>
    [Test] procedure HistoryThatCannotBeRead;
    /// <summary>A program that holds a file is named.</summary>
    [Test] procedure HolderIsNamed;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Temp,
  DRagLint.Core.Encoding,
  DRagLint.Console.History,
  DragLint.Plugin.FileHolder,
  DragLint.Plugin.ProcRun;

const
  ROW     = '{"rule":"unreadable-files","severity":"warning","file_path":"C:\\p\\Held.pas","start_line":0,"message":"SKIP Held","kind":"notice"}';
  FINDING = '{"rule":"empty-except","file_path":"C:\\p\\A.pas","start_line":7,"message":"m"}';

type
  TUnread = TArray<TPair<string, string>>;

procedure TDLV280UnreadFilesTest.ArrayLosesTheRow;
begin
  var LUnread: TUnread;
  var LText: string:= WithoutUnreadFiles('[' + FINDING + ',' + ROW + ']', LUnread);
  Assert.AreEqual('[' + FINDING + ']', LText);
  Assert.AreEqual(1, Integer(Length(LUnread)));
  Assert.AreEqual('C:\p\Held.pas', LUnread[0].Key);
  Assert.AreEqual('SKIP Held', LUnread[0].Value);
end;

procedure TDLV280UnreadFilesTest.ObjectLosesTheMember;
begin
  var LUnread: TUnread;
  Assert.AreEqual('{"findings":[' + FINDING + ']}', WithoutUnreadFiles('{"findings":[' + FINDING + '],"unreadable_files":[' + ROW + ']}', LUnread));
  Assert.AreEqual(1, Integer(Length(LUnread)));
end;

procedure TDLV280UnreadFilesTest.OtherTextStays;
begin
  var LUnread: TUnread;
  Assert.AreEqual('note'#10'[]', WithoutUnreadFiles('note'#10'[' + ROW + ']', LUnread));
  var LPlain: string:= '[ ' + FINDING + ' ]'#13#10;
  Assert.AreEqual(LPlain, WithoutUnreadFiles(LPlain, LUnread));
  Assert.AreEqual(0, Integer(Length(LUnread)));
  Assert.AreEqual('cut off [unreadable-files', WithoutUnreadFiles('cut off [unreadable-files', LUnread));
end;

procedure TDLV280UnreadFilesTest.HookIsTold;
begin
  var LTold: string:= '';
  var LWas: TProc<string, string>:= GUnreadFileHook;
  GUnreadFileHook:= procedure(pPath, pReason: string) begin LTold:= LTold + pPath + '=' + pReason + ';'; end;
  try
    Assert.AreEqual('[]', JsonRunOutput('[' + ROW + ']', ''));
  finally
    GUnreadFileHook:= LWas;
  end;
  Assert.AreEqual('C:\p\Held.pas=SKIP Held;', LTold);
end;

procedure TDLV280UnreadFilesTest.HistoryThatCannotBeRead;
begin
  var LFile: string:= TPath.Combine(TDLTemp.NewTestDir('V280lock28', 'History'), 'state.json');
  Assert.AreEqual('', LoadHistory(LFile));
  SaveHistory(LFile, SetLastProject('', 'C:\p\App.dproj'));
  var LHold: TFileStream:= TFileStream.Create(LFile, fmOpenReadWrite or fmShareExclusive);
  try
    Assert.WillRaise(procedure begin LoadHistory(LFile); end, ESettingsUnreadable);
  finally
    LHold.Free;
  end;
  Assert.AreEqual('C:\p\App.dproj', LastProject(LoadHistory(LFile)));
  TFile.WriteAllText(LFile, '[1]', TEncoding.ASCII);
  Assert.WillRaise(procedure begin LoadHistory(LFile); end, EDLHistoryDamaged);
  TFile.WriteAllText(LFile, '{"last":', TEncoding.ASCII);
  Assert.WillRaise(procedure begin LoadHistory(LFile); end, EDLHistoryDamaged);
end;

procedure TDLV280UnreadFilesTest.HolderIsNamed;
begin
  var LFile: string:= TPath.Combine(TDLTemp.NewTestDir('V280lock28', 'Holder'), 'held.txt');
  TFile.WriteAllText(LFile, 'x', TEncoding.ASCII);
  Assert.AreEqual('', ProgramsHolding(LFile));
  var LHold: TFileStream:= TFileStream.Create(LFile, fmOpenReadWrite or fmShareExclusive);
  try
    Assert.Contains(ProgramsHolding(LFile), '(process ' + GetCurrentProcessId.ToString + ')');
  finally
    LHold.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280UnreadFilesTest);

end.