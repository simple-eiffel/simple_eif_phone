note
	description: "[
		Where the phone was, from one GPS reading. Latitude and longitude are in
		degrees, altitude in meters, speed in meters per second, bearing in degrees
		clockwise from true north, accuracy in meters (the radius Android is 68
		percent sure of), and time in milliseconds since 1970 (UTC). Altitude, speed,
		bearing and accuracy can be missing; `has_altitude' and the others say.
	]"
	author: "Larry Rix"

class
	PHONE_FIX

inherit
	PHONE_FIX_WIRE

create
	make, make_from_wire

feature {NONE} -- Initialization

	make (a_latitude, a_longitude: REAL_64)
			-- A fix at `a_latitude', `a_longitude', with nothing else known.
		require
			latitude_valid: is_latitude (a_latitude)
			longitude_valid: is_longitude (a_longitude)
		do
			latitude := a_latitude
			longitude := a_longitude
		ensure
			latitude_set: latitude = a_latitude
			longitude_set: longitude = a_longitude
			bare: not has_altitude and not has_speed and not has_bearing and not has_accuracy
		end

	make_from_wire (a_fields: LIST [READABLE_STRING_32])
			-- The fix in `a_fields', as the Java helper sends it.
		require
			is_wire: is_wire (a_fields)
		do
			make (a_fields.i_th (1).to_double, a_fields.i_th (2).to_double)
			if not a_fields.i_th (3).is_empty then
				altitude := a_fields.i_th (3).to_double
				has_altitude := True
			end
			if not a_fields.i_th (4).is_empty then
				speed := a_fields.i_th (4).to_double.max (0.0)
				has_speed := True
			end
			if not a_fields.i_th (5).is_empty then
				bearing := a_fields.i_th (5).to_double
				has_bearing := True
			end
			if not a_fields.i_th (6).is_empty then
				accuracy := a_fields.i_th (6).to_double.max (0.0)
				has_accuracy := True
			end
			time := a_fields.i_th (7).to_integer_64
			if a_fields.count >= 8 then
				elapsed_ms := a_fields.i_th (8).to_integer_64
				has_elapsed := elapsed_ms > 0
			end
		ensure
			altitude_iff_given: has_altitude = not a_fields.i_th (3).is_empty
			speed_iff_given: has_speed = not a_fields.i_th (4).is_empty
			bearing_iff_given: has_bearing = not a_fields.i_th (5).is_empty
			accuracy_iff_given: has_accuracy = not a_fields.i_th (6).is_empty
		end

feature -- Access

	latitude: REAL_64
			-- Degrees north of the equator; negative is south.

	longitude: REAL_64
			-- Degrees east of Greenwich; negative is west.

	altitude: REAL_64
			-- Meters above the WGS 84 ellipsoid, if `has_altitude'.

	speed: REAL_64
			-- Meters per second over the ground, if `has_speed'.

	bearing: REAL_64
			-- Degrees clockwise from true north, if `has_bearing'.

	accuracy: REAL_64
			-- Meters, if `has_accuracy'.

	time: INTEGER_64
			-- Milliseconds since 1970-01-01 UTC, by the GPS's clock (not the phone's).

	elapsed_ms: INTEGER_64
			-- When the fix was made, on the phone's boot clock (Android's elapsedRealtime,
			-- CLOCK_BOOTTIME), if `has_elapsed': the way to tell how old a fix is.

	has_elapsed: BOOLEAN

	speed_in_miles_per_hour: REAL_64
			-- `speed', in miles per hour.
		require
			has_speed: has_speed
		do
			Result := speed * Miles_per_hour_per_meter_per_second
		ensure
			not_negative: Result >= 0.0
		end

feature -- Status

	has_altitude: BOOLEAN
	has_speed: BOOLEAN
	has_bearing: BOOLEAN
	has_accuracy: BOOLEAN

feature -- Constants

	Miles_per_hour_per_meter_per_second: REAL_64 = 2.2369362920544
			-- 3600 / 1609.344.

invariant
	latitude_valid: is_latitude (latitude)
	longitude_valid: is_longitude (longitude)
	speed_not_negative: speed >= 0.0
	accuracy_not_negative: accuracy >= 0.0

end
