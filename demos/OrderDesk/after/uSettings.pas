unit uSettings;

/// <summary>The settings of the order desk, kept in an ini file beside the data.</summary>

interface

type
  /// <summary>User settings. Load reads them, Save writes them.</summary>
  TSettings = class
  private
    FFileName: string;
    FCompanyName: string;
    FVatPercent: Double;
    FAutoSaveMinutes: Integer;
  public
    /// <summary>Constructor; sets the default values.</summary>
    /// <param name="AFileName">The ini file; it need not exist yet.</param>
    constructor Create(const AFileName: string);
    /// <summary>Reads the ini file; keeps the defaults for missing entries.</summary>
    procedure Load;
    /// <summary>Writes the ini file.</summary>
    procedure Save;
    /// <summary>Name printed on the report.</summary>
    property CompanyName: string read FCompanyName write FCompanyName;
    /// <summary>Value added tax in percent.</summary>
    property VatPercent: Double read FVatPercent write FVatPercent;
    /// <summary>Minutes between two automatic saves; 0 switches them off.</summary>
    property AutoSaveMinutes: Integer read FAutoSaveMinutes write FAutoSaveMinutes;
  end;

/// <summary>The folder of the data and settings files.</summary>
/// <returns>The folder of the program.</returns>
function DefaultDataFolder: string;

implementation

uses
  System.SysUtils,
  System.IniFiles;

const
  SectionName = 'OrderDesk';
  KeyCompany = 'Company';
  KeyVat = 'VatPercent';
  KeyAutoSave = 'AutoSaveMinutes';
  DefaultVat = 19;
  DefaultAutoSave = 5;

function DefaultDataFolder: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

constructor TSettings.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FCompanyName := 'Harbor Office Supplies';
  FVatPercent := DefaultVat;
  FAutoSaveMinutes := DefaultAutoSave;
end;

procedure TSettings.Load;
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(FFileName);
  try
    FCompanyName := Ini.ReadString(SectionName, KeyCompany, FCompanyName);
    FVatPercent := Ini.ReadFloat(SectionName, KeyVat, FVatPercent);
    FAutoSaveMinutes := Ini.ReadInteger(SectionName, KeyAutoSave, FAutoSaveMinutes);
  finally
    Ini.Free;
  end;
end;

procedure TSettings.Save;
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(FFileName);
  try
    Ini.WriteString(SectionName, KeyCompany, FCompanyName);
    Ini.WriteFloat(SectionName, KeyVat, FVatPercent);
    Ini.WriteInteger(SectionName, KeyAutoSave, FAutoSaveMinutes);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

end.
