unit uOrderDeskDb;

{ The database of the demo: a Firebird file that the program opens itself, without a Firebird server. }

interface

uses
  FireDAC.Comp.Client;

/// <summary>Full name of a file in the folder of the demo, two folders above the program.</summary>
/// <param name="pName">The file name without a path.</param>
/// <returns>The full name; the file need not exist.</returns>
function DemoFile(const pName: string): string;

/// <summary>Creates the database and runs the script in it. An existing file is left as it is.</summary>
/// <param name="pDatabase">Full name of the database file.</param>
/// <param name="pScript">Full name of the script; its statements end with a semicolon.</param>
/// <exception cref="Exception">Firebird refused; a half-made file is deleted.</exception>
procedure CreateDatabase(const pDatabase, pScript: string);

/// <summary>Opens the database.</summary>
/// <param name="pDatabase">Full name of the database file.</param>
/// <returns>An open connection; the caller frees it.</returns>
/// <exception cref="Exception">The file or the Firebird client library is missing.</exception>
/// <remarks>Use a connection in one thread at a time only.</remarks>
function OpenDatabase(const pDatabase: string): TFDConnection;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Pool,
  FireDAC.DApt,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.ConsoleUI.Wait;

const
  { set it when fbclient.dll is not on the PATH }
  CLIENT_VARIABLE = 'ORDERDESK_FBCLIENT';
  MODE_OPEN = 'Open';
  MODE_CREATE = 'Create';

var
  DriverLink: TFDPhysFBDriverLink;

function DemoFile(const pName: string): string;
begin
  Result:= TPath.GetFullPath(TPath.Combine(TPath.Combine(ExtractFilePath(ParamStr(0)), '..\..'), pName));
end;

function Connect(const pDatabase, pMode: string): TFDConnection;
begin
  Result:= TFDConnection.Create(nil);
  try
    Result.LoginPrompt:= False;
    Result.ResourceOptions.SilentMode:= True;
    Result.Params.Values['DriverID']:= 'FB';
    Result.Params.Values['Database']:= pDatabase;
    Result.Params.Values['User_Name']:= 'SYSDBA';
    Result.Params.Values['CharacterSet']:= 'UTF8';
    Result.Params.Values['OpenMode']:= pMode;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

procedure RunScript(const pDatabase, pScript: string);
var
  Connection: TFDConnection;
  Statement: string;
begin
  Connection:= Connect(pDatabase, MODE_CREATE);
  try
    for Statement in TFile.ReadAllText(pScript).Split([';']) do
      if Statement.Trim <> '' then
        Connection.ExecSQL(Statement);
  finally
    Connection.Free;
  end;
end;

procedure CreateDatabase(const pDatabase, pScript: string);
begin
  if TFile.Exists(pDatabase) then
    Exit;
  try
    RunScript(pDatabase, pScript);
  except
    if TFile.Exists(pDatabase) then
      TFile.Delete(pDatabase);
    raise;
  end;
end;

function OpenDatabase(const pDatabase: string): TFDConnection;
begin
  Result:= Connect(pDatabase, MODE_OPEN);
end;

initialization
  DriverLink:= TFDPhysFBDriverLink.Create(nil);
  DriverLink.VendorLib:= GetEnvironmentVariable(CLIENT_VARIABLE);

finalization
  DriverLink.Free;

end.
