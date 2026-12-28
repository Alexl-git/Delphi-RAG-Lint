unit DLT.OwnHosts;

/// <summary>The names under which this computer is known.</summary>

interface

/// <summary>This computer's name and its IPv4 addresses.</summary>
/// <returns>The name first; only the name when Winsock does not start or knows no address.</returns>
/// <remarks>Asks the network: never while the program starts (an initialization section, a list of check names), a question there hung the start.</remarks>
function OwnHosts: TArray<string>;

implementation

uses
  Winapi.Winsock2,
  System.SysUtils;

const
  WINSOCK_2_2 = $0202;
  IPV4_BYTES = 4;
  NAME_CHARS = 256;

function OwnHosts: TArray<string>;
var
  Wsa: TWSAData;
  Name: array[0..NAME_CHARS - 1] of AnsiChar;
begin
  Result := [GetEnvironmentVariable('COMPUTERNAME')];
  if WSAStartup(WINSOCK_2_2, Wsa) <> 0 then
    Exit;
  try
    if gethostname(@Name[0], SizeOf(Name)) <> 0 then
      Exit;
    var Host: PHostEnt := gethostbyname(@Name[0]);
    if (Host = nil) or (Host.h_addrtype <> AF_INET) or (Host.h_length <> IPV4_BYTES) then
      Exit;
    var P: PPAnsiChar := PPAnsiChar(Host.h_addr_list);
    while (P <> nil) and (P^ <> nil) do
    begin
      var B: PByte := PByte(P^);
      Result := Result + [Format('%d.%d.%d.%d', [B[0], B[1], B[2], B[3]])];
      Inc(P);
    end;
  finally
    WSACleanup;
  end;
end;

end.