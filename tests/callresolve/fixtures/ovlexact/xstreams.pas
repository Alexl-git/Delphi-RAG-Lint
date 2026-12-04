unit xstreams;

interface

uses
  System.Classes;

type
  IXStream = interface
    ['{7B1C2D3E-1111-4222-8333-444455556677}']
    function WriteB(const S: string): Boolean; overload;
    function WriteB(const S: TStringList): Boolean; overload;
    function WriteB(const ABool: Boolean): Boolean; overload;
    function WriteB(const A8Bit: Byte): Boolean; overload;
    function WriteB(const A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADouble: Double; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADT: TDateTime; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var S: string): Boolean; overload;
    function Read(var A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
  end;

  TXStream = class(TMemoryStream, IXStream)
  public
    function WriteB(const S: string): Boolean; overload;
    function WriteB(const S: TStringList): Boolean; overload;
    function WriteB(const ABool: Boolean): Boolean; overload;
    function WriteB(const A8Bit: Byte): Boolean; overload;
    function WriteB(const A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADouble: Double; const ALittleEndian: Boolean = True): Boolean; overload;
    function WriteB(const ADT: TDateTime; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var S: string): Boolean; overload;
    function Read(var A32Bit: Integer; const ALittleEndian: Boolean = True): Boolean; overload;
    function Read(var A64Bit: Int64; const ALittleEndian: Boolean = True): Boolean; overload;
  end;

implementation

function TXStream.WriteB(const S: string): Boolean; begin Result := True; end;
function TXStream.WriteB(const S: TStringList): Boolean; begin Result := True; end;
function TXStream.WriteB(const ABool: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const A8Bit: Byte): Boolean; begin Result := True; end;
function TXStream.WriteB(const A32Bit: Integer; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const A64Bit: Int64; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const ADouble: Double; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.WriteB(const ADT: TDateTime; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.Read(var S: string): Boolean; begin Result := True; end;
function TXStream.Read(var A32Bit: Integer; const ALittleEndian: Boolean): Boolean; begin Result := True; end;
function TXStream.Read(var A64Bit: Int64; const ALittleEndian: Boolean): Boolean; begin Result := True; end;

end.
