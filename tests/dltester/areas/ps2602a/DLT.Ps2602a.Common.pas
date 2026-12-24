unit DLT.Ps2602a.Common;

/// <summary>What the two live-Firebird twins of area ps2602a share: one run of the engine's `repo` verb on one scratch repository, with every output collected, and the row counts of `repo info --json`.</summary>
/// <remarks>The engine is TT3.HermeticExe (no drag-lint.json beside it, as the runners' Get-HermeticEngine), always a spawned process: an in-process run would load fbclient.dll into the tester and keep the scratch folder locked.</remarks>

interface

uses
  System.SysUtils,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One twin run: scratch folder, private embedded Firebird, one scratch database, the engine calls made against it.</summary>
  /// <remarks>Create sets FIREBIRD for the children, Destroy restores it and deletes the folder. One instance at a time.</remarks>
  TFbLive = class
  strict private
    FFx: TC4Fx;
    FAll: TStringBuilder;
    FSavedFb: string;
    FConnection: string;
    function InfoValue(const pRepo, pPath: string): string;
  public
    /// <summary>Makes the private Firebird and the scratch database.</summary>
    /// <param name="pTag">Tag of the scratch folder.</param>
    /// <param name="pScript">SQL script that creates the database, relative to the repo root.</param>
    /// <exception cref="EDLFbScratch">The database could not be created: the twin is red, never skipped.</exception>
    constructor Create(const pTag, pScript: string);
    /// <summary>Restores FIREBIRD and deletes the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Runs `drag-lint repo pArgs...` and collects its output in AllOutput.</summary>
    /// <param name="pArgs">Arguments after `repo`.</param>
    /// <returns>Exit code and output.</returns>
    function Repo(const pArgs: array of string): TDLProcResult;
    /// <summary>A path in the scratch folder.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>The absolute path.</returns>
    function P(const pName: string): string;
    /// <summary>Row count of one repository table, from `repo info --json`.</summary>
    /// <param name="pRepo">Repository file.</param>
    /// <param name="pTable">DL_ table name.</param>
    /// <returns>The count; -1 when the verb failed or did not report the table.</returns>
    function Rows(const pRepo, pTable: string): Integer;
    /// <summary>One DL_META value, from `repo info --json`.</summary>
    /// <param name="pRepo">Repository file.</param>
    /// <param name="pKey">Meta key.</param>
    /// <returns>The value; '' when absent.</returns>
    function Meta(const pRepo, pKey: string): string;
    /// <summary>stdout and stderr of every Repo call so far.</summary>
    /// <returns>The text.</returns>
    function AllOutput: string;
    /// <summary>The connection string of the scratch database.</summary>
    property Connection: string read FConnection;
    /// <summary>The scratch folder.</summary>
    /// <returns>Absolute path.</returns>
    function Work: string;
  end;

  /// <summary>The script of one twin: runs every section and records its checks.</summary>
  TFbLiveScript = reference to procedure(pRec: TC4Rec);

/// <summary>Runs a twin script, or books every check as SKIP when no Firebird 4 is installed.</summary>
/// <param name="pRec">Recorder.</param>
/// <param name="pIds">Every check id of the twin.</param>
/// <param name="pScript">The script.</param>
/// <remarks>The missing install is the ONLY skip: with Firebird 4 present any set-up failure leaves the exception to DUnitX (red).</remarks>
procedure RunFbLive(pRec: TC4Rec; const pIds: array of string; const pScript: TFbLiveScript);

implementation

uses
  System.JSON,
  DLT.FbScratch,
  DLT.T3s1.Common;

const
  NO_COUNT = -1;

procedure RunFbLive(pRec: TC4Rec; const pIds: array of string; const pScript: TFbLiveScript);
begin
  if TDLFbScratch.Home <> '' then
  begin
    pScript(pRec);
    Exit;
  end;
  for var Id: string in pIds do
    pRec.Add(Id, True, 'SKIP: no Firebird 4 installed for an embedded scratch database');
end;

function TFbLive.InfoValue(const pRepo, pPath: string): string;
begin
  Result:= '';
  var R: TDLProcResult:= Repo(['info', '--json', '--repo', pRepo]);
  if R.ExitCode <> 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if Assigned(J) then
      J.TryGetValue<string>(pPath, Result);
  finally
    J.Free;
  end;
end;

constructor TFbLive.Create(const pTag, pScript: string);
begin
  inherited Create;
  FAll:= TStringBuilder.Create;
  FFx:= TC4Fx.Create(pTag);
  FSavedFb:= TDLFbScratch.UseEmbed(FFx.P('fbembed'));
  TDLFbScratch.Embed(FFx.P('fbembed'));
  FConnection:= TDLFbScratch.CreateDb(FFx.P('fbembed'), FFx.P('scratch.fdb'), pScript);
end;

destructor TFbLive.Destroy;
begin
  if Assigned(FFx) then
    TDLFbScratch.RestoreEnv(FSavedFb);
  FFx.Free;
  FAll.Free;
  inherited;
end;

function TFbLive.Repo(const pArgs: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo'];
  for var A: string in pArgs do
    Args:= Args + [A];
  Result:= TDLProcess.Run(TT3.HermeticExe, Args, FFx.Work);
  FAll.AppendLine(Result.Both);
end;

function TFbLive.P(const pName: string): string;
begin
  Result:= FFx.P(pName);
end;

function TFbLive.Rows(const pRepo, pTable: string): Integer;
begin
  Result:= StrToIntDef(InfoValue(pRepo, 'tables.' + pTable), NO_COUNT);
end;

function TFbLive.Meta(const pRepo, pKey: string): string;
begin
  Result:= InfoValue(pRepo, 'meta.' + pKey);
end;

function TFbLive.AllOutput: string;
begin
  Result:= FAll.ToString;
end;

function TFbLive.Work: string;
begin
  Result:= FFx.Work;
end;

end.