unit uNet;
interface
uses System.SysUtils, System.Classes, Winapi.Windows, IdFTP, IdExplicitTLSClientServerBase, FireDAC.Comp.Client;
type
  TConnBox = class
    FConn: TFDConnection;
    procedure Prepare;
    procedure Open1;
    procedure Go;
  end;
procedure SendPlain;
procedure SendTls;
procedure Start;
implementation
const
  SERVER_A = '10.20.30.40,1433'; // HIT hardcoded-ip-address
  SERVER_B = '10.20.30.40\SQLEXPRESS'; // HIT hardcoded-ip-address
  SERVER_C = '10.20.30.40:3050'; // HIT hardcoded-ip-address
  SERVER_D = '10.20.30.40;Database=Main'; // HIT hardcoded-ip-address
  OID_X = '1.3.6.1.4.1.311'; // OK hardcoded-ip-address
procedure SendPlain;
var F: TIdFTP;
begin
  F := TIdFTP.Create(nil); // HIT cleartext-protocol
  try
    F.Connect;
  finally
    F.Free;
  end;
end;
procedure SendTls;
var F: TIdFTP;
begin
  F := TIdFTP.Create(nil); // OK cleartext-protocol
  try
    F.UseTLS := utUseExplicitTLS;
    F.Connect;
  finally
    F.Free;
  end;
end;
procedure TConnBox.Prepare;
begin
  FConn.Params.Password := ''; // HIT empty-db-password
end;
procedure TConnBox.Open1;
begin
  Prepare;
  FConn.Connected := True;
end;
procedure TConnBox.Go;
var Link: TFDConnection;
begin
  Link := FConn;
  Link.Params.Password := ''; // HIT empty-db-password
  Link.Open;
end;
procedure Start;
var SI: TStartupInfo; PI: TProcessInformation; App: PChar;
begin
  App := nil;
  CreateProcess(App, 'tool.exe /x', nil, nil, False, 0, nil, nil, SI, PI);
  CreateProcess(nil, 'tool.exe /x', nil, nil, False, 0, nil, nil, SI, PI); // HIT process-bare-exe-name
  CreateProcess('C:\Tools\tool.exe', 'tool.exe /x', nil, nil, False, 0, nil, nil, SI, PI); // OK process-bare-exe-name
end;
end.