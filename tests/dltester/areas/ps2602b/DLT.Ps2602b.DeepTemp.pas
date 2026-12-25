unit DLT.Ps2602b.DeepTemp;

/// <summary>dl-data-paradox with a job temp folder too deep for the BDE (net folder above 126 characters): the module takes a
/// short folder of its own and removes it again (RACE27, 2.7).</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The BDE folder limit and the module's way around it.</summary>
  [TestFixture]
  [Category('ps2602b')]
  TDLPs2602bDeepTempTest = class
  public
    /// <summary>A job temp folder of about 180 characters: the open succeeds, the tables are listed, and no dlpdx- folder
    /// stays behind.</summary>
    [Test] procedure DeepJobTempOpensAndLeavesNothing;
    /// <summary>A netdir of the caller that is longer than 126 characters is refused with a message that names the limit.</summary>
    [Test] procedure LongNetDirOfTheCallerIsRefusedWithTheLimit;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.BdeGate,
  DLT.WorkDir,
  DLT.Ps2602b.Common,
  DLT.Ps2602b.Pdx;

const
  DEEP_LEN = 180;
  LONG_NET_LEN = 140;

/// <summary>A folder below pBase with a full name of exactly pLen characters; created.</summary>
function DeepDir(const pBase: string; pLen: Integer): string;
const
  PART = 20;
begin
  Result:= pBase;
  while pLen - Length(Result) > PART + 1 do
    Result:= Result + '\' + StringOfChar('a', PART);  // dl:ok concat-in-loop@2b23 -- REVIEWED 2026-12-24 RACE27: a handful of path levels
  Result:= Result + '\' + StringOfChar('b', pLen - Length(Result) - 1);
  TDirectory.CreateDirectory(Result);
end;

/// <summary>The module's own short folders that exist now.</summary>
function ShortFolders: Integer;
begin
  Result:= Length(TDirectory.GetDirectories(GetEnvironmentVariable('LOCALAPPDATA'), 'dlpdx-*'));
end;

procedure TDLPs2602bDeepTempTest.DeepJobTempOpensAndLeavesNothing;
begin
  if not TPdx.HasBde then
  begin
    Assert.Pass('SKIP: no 32-bit BDE installed');
    Exit;
  end;
  var Why: string;
  var Gate: IBdeGate:= TDLBdeGate.Enter(Why);
  if not Assigned(Gate) then
  begin
    Assert.Pass(Why);
    Exit;
  end;
  var Module: TPrivateExe:= TPdx.Module;
  Assert.IsTrue(Module.Ok, Module.Detail);
  var Work: string:= NewShortWork('ps2602bdeep');
  try
    var Data: string:= TPdx.CopyTables(TPath.Combine(Work, 'data'));
    var Deep: string:= DeepDir(Work, DEEP_LEN);
    var Before: Integer:= ShortFolders;
    var Run: TPdxRun:= TPdxRun.Create(Module.Path, Work, [TPdx.Hello,
      TPdx.Open('{"directory":' + TPdx.Quote(Data) + '}', 'deep', Deep), '{"t":"list-tables"}', '{"t":"close"}']);  // dl:ok path-traversal@0490 -- REVIEWED 2026-12-24 RACE27: a JSON message; its paths are the test's own scratch folders
    try
      Assert.IsTrue(Assigned(Run.Msg('opened')) and Assigned(Run.Msg('tables')), Run.Dump);
    finally
      Run.Free;
    end;
    Assert.AreEqual(Before, ShortFolders, 'the short folder of the module is removed');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2602bDeepTempTest.LongNetDirOfTheCallerIsRefusedWithTheLimit;
begin
  if not TPdx.HasBde then
  begin
    Assert.Pass('SKIP: no 32-bit BDE installed');
    Exit;
  end;
  var Why: string;
  var Gate: IBdeGate:= TDLBdeGate.Enter(Why);
  if not Assigned(Gate) then
  begin
    Assert.Pass(Why);
    Exit;
  end;
  var Module: TPrivateExe:= TPdx.Module;
  Assert.IsTrue(Module.Ok, Module.Detail);
  var Work: string:= NewShortWork('ps2602bnet');
  try
    var Data: string:= TPdx.CopyTables(TPath.Combine(Work, 'data'));
    var Net: string:= DeepDir(Work, LONG_NET_LEN);
    var Run: TPdxRun:= TPdxRun.Create(Module.Path, Work, [TPdx.Hello,
      TPdx.Open(Format('{"directory":%s,"netdir":%s}', [TPdx.Quote(Data), TPdx.Quote(Net)]), 'long', TPath.Combine(Work, 'job')),
      '{"t":"close"}']);
    try
      Assert.Contains(Run.Error(2, 'msg'), '126', Run.Dump);
    finally
      Run.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLPs2602bDeepTempTest);

end.