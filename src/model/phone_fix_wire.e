note
	description: "[
		The rules for a GPS fix as it crosses from Java: seven fields, in order
		latitude, longitude, altitude, speed, bearing, accuracy and time. The first
		two are degrees in range, the next four are numbers or empty (Android did
		not have the value), and time is whole milliseconds since 1970.
	]"
	author: "Larry Rix"

class
	PHONE_FIX_WIRE

feature -- Queries

	is_latitude (a_value: REAL_64): BOOLEAN
			-- Is `a_value' a latitude, in degrees?
		do
			Result := a_value >= -90.0 and a_value <= 90.0
		end

	is_longitude (a_value: REAL_64): BOOLEAN
			-- Is `a_value' a longitude, in degrees?
		do
			Result := a_value >= -180.0 and a_value <= 180.0
		end

	is_wire (a_fields: LIST [READABLE_STRING_32]): BOOLEAN
			-- Are `a_fields' the fields of a fix: seven, or eight with the boot-clock time?
		do
			Result := (a_fields.count = Field_count or (a_fields.count = Field_count + 1 and then a_fields.i_th (Field_count + 1).is_integer_64))
				and then a_fields.i_th (1).is_double and then is_latitude (a_fields.i_th (1).to_double)
				and then a_fields.i_th (2).is_double and then is_longitude (a_fields.i_th (2).to_double)
				and then across 3 |..| 6 as ic all a_fields.i_th (ic).is_empty or else a_fields.i_th (ic).is_double end
				and then a_fields.i_th (7).is_integer_64
		ensure
			seven_or_eight: Result implies (a_fields.count = Field_count or a_fields.count = Field_count + 1)
		end

feature -- Constants

	Field_count: INTEGER = 7
			-- Fields in a fix on the wire.

end
