unit uDocs;

interface

uses
  System.SysUtils, System.Classes;

/// <summary>Opens a pipe.</summary>
/// <exception cref="EOSError">The system refuses.</exception>
procedure OpenPipe;

/// <summary>Opens a file.</summary>
/// <param name="pPath">The file.</param>
/// <exception cref="EFOpenError">There is no such file.</exception>
procedure OpenFile(const pPath: string);

/// <summary>Opens a file.</summary>
/// <param name="pPath">The file.</param>
/// <exception cref="EConvertError">Nothing here raises it.</exception>
procedure OpenOther(const pPath: string);

/// <summary>Takes anything.</summary>
/// <param name="pAny"><!-- drag-lint:auto --></param>
/// <param name="pMine"></param>
procedure Take(var pAny; pMine: Integer);

implementation

procedure OpenPipe;
begin
  RaiseLastOSError;
end;

procedure OpenFile(const pPath: string);
begin
  TFileStream.Create(pPath).Free;
end;

procedure OpenOther(const pPath: string);
begin
  TFileStream.Create(pPath).Free;
  RaiseLastOSError;
end;

procedure Take(var pAny; pMine: Integer);
begin
end;

end.
