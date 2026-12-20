unit System.Zip;

{ Stand-in for the RTL unit System.Zip: only the members the taint catalogue names, so the fixture resolves TZipFile
  without a library index. }

interface

uses
  System.Classes;

type
  TZipFile = class
  private
    function GetFileName(Index: Integer): string;
    function GetFileNames: TArray<string>;
    function GetFileCount: Integer;
  public
    procedure Open(const AFileName: string);
    procedure Extract(const FileName: string; const Path: string = ''; CreateSubdirs: Boolean = True);
    procedure Read(const FileName: string; out Bytes: TBytes);
    property FileCount: Integer read GetFileCount;
    property FileNames: TArray<string> read GetFileNames;
    property FileName[Index: Integer]: string read GetFileName;
  end;

implementation

function TZipFile.GetFileName(Index: Integer): string;
begin
  Result := '';
end;

function TZipFile.GetFileNames: TArray<string>;
begin
  Result := nil;
end;

function TZipFile.GetFileCount: Integer;
begin
  Result := 0;
end;

procedure TZipFile.Open(const AFileName: string);
begin
end;

procedure TZipFile.Extract(const FileName: string; const Path: string; CreateSubdirs: Boolean);
begin
end;

procedure TZipFile.Read(const FileName: string; out Bytes: TBytes);
begin
end;

end.
