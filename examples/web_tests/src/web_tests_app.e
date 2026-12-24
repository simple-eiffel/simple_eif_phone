note
	description: "[
		Tests of PHONE_WEB on a phone, against real servers: `eifphone test' runs it.
		It needs the internet. What it sends is the ten digits, to an echo service.
	]"
	author: "Larry Rix"

class
	WEB_TESTS_APP

create
	make

feature {NONE} -- Initialization

	make
		local
			l_file: RAW_FILE
			l_title: PHONE_LABEL
			i: INTEGER
		do
			create phone.make
			create t.make (phone.log)
			create web.make (phone.controls)
			create services.make (phone.controls)
			create pictures.make (phone.controls)
			create l_title.make (phone.controls, {STRING_32} "Web tests")
			folder := phone.storage.internal_path
			got := folder + "/got.json"
			digits := folder + "/digits.txt"
			create l_file.make_create_read_write (digits)
			l_file.put_string ("0123456789")
			l_file.close
			create l_file.make_create_read_write (folder + "/two.png")
			from i := 1 until i > Two_pixels.count loop
				l_file.put_character ((hexadecimal (Two_pixels [i]) * 16 + hexadecimal (Two_pixels [i + 1])).to_character_8)
				i := i + 2
			end
			l_file.close
			forget (got)
			phone.controls.show (l_title)
			t.begin (Total)
			next
			phone.run_controls
		end

feature {NONE} -- Access

	phone: SIMPLE_EIF_PHONE
	t: PHONE_TEST_LOG
	web: PHONE_WEB
	services: PHONE_SERVICES
	pictures: PHONE_PICTURES

	folder, got, digits: STRING_8

	stage: INTEGER
			-- The test under way.

	canceled: INTEGER
			-- How many answers the canceled requests gave.

	Total: INTEGER = 12

	Two_pixels: STRING_8 = "89504e470d0a1a0a0000000d4948445200000002000000010806000000f4227f8a0000000e49444154789c63f8cfc000420d000f7a037e77e97f970000000049454e44ae426082"
			-- A PNG of two pixels: red, and blue half seen through.

	Echo: STRING_8 = "https://postman-echo.com/"

feature {NONE} -- Tests

	next
			-- Begin the next test; its answer begins the one after.
		do
			stage := stage + 1
			inspect stage
			when 1 then
				web.fetch ("https://api.weather.gov/alerts/active?area=GA", "Accept: application/geo+json", got.to_string_32, agent heard)
			when 2 then
				web.fetch (Echo + "status/404", "", (folder + "/missing").to_string_32, agent heard)
			when 3 then
				web.fetch ("https://google.com/", "", (folder + "/moved").to_string_32, agent heard)
			when 4 then
				web.fetch ("https://expired.badssl.com/", "", (folder + "/expired").to_string_32, agent heard)
			when 5 then
				web.fetch ("https://no-such-host.invalid/", "", (folder + "/nowhere").to_string_32, agent heard)
			when 6 then
				web.fetch (Echo + "get", "", (folder + "/no/such/folder").to_string_32, agent heard)
			when 7 then
				web.send_part (Echo + "post", "Content-Type: text/plain%NX-Test: a b", digits.to_string_32, 3, 4, agent heard)
			when 8 then
				web.send_part (Echo + "post", "", digits.to_string_32, 8, 4, agent heard)
			when 9 then
				web.fetch (Echo + "delay/8", "", (folder + "/late1").to_string_32, agent heard_cancel)
				web.fetch (Echo + "delay/8", "", (folder + "/late2").to_string_32, agent heard_cancel)
				services.after (1500, agent web.cancel)
				services.after (4000, agent cancel_checked)
			when 10 then
				pictures.read ((folder + "/two.png").to_string_32, 2, 1, agent seen)
			when 11 then
				pictures.read ((folder + "/two.png").to_string_32, 1, 1, agent seen)
			when 12 then
				pictures.read (digits.to_string_32, 2, 1, agent seen)
			else
				t.finish
			end
		end

	heard (a_status: INTEGER; a_detail: READABLE_STRING_32)
			-- Check the answer of `stage', and go on.
		do
			phone.log.info ("web " + stage.out + ": " + a_status.out + " " + a_detail.head (300).to_string_8)
			inspect stage
			when 1 then
				told ("file_fetched", a_status = 200 and a_detail.is_integer and then (a_detail.to_integer > 0 and size_of (got) = a_detail.to_integer))
			when 2 then
				told ("refusal_told", a_status = 404 and size_of (folder + "/missing") < 0)
			when 3 then
				told ("redirect_not_followed", a_status = 301 and size_of (folder + "/moved") < 0)
			when 4 then
				told ("bad_certificate", a_status = 0 and a_detail.same_string ({STRING_32} "secure"))
			when 5 then
				told ("no_such_host", a_status = 0 and a_detail.same_string ({STRING_32} "offline"))
			when 6 then
				told ("no_such_folder", a_status = 0 and a_detail.same_string ({STRING_32} "file"))
			when 7 then
				told ("part_sent", a_status = 200 and a_detail.has_substring ({STRING_32} "%"3456%"") and a_detail.has_substring ({STRING_32} "a b"))
			when 8 then
				told ("part_past_the_end", a_status = 0 and a_detail.same_string ({STRING_32} "file"))
			else
			end
			next
		end

	seen (a_pixels: POINTER)
			-- Check the picture of `stage', and go on.
		local
			p: MANAGED_POINTER
		do
			inspect stage
			when 10 then
				if a_pixels /= default_pointer then
					create p.share_from_pointer (a_pixels, 8)
					told ("picture_read", p.read_natural_8 (0) = 255 and p.read_natural_8 (1) = 0 and p.read_natural_8 (2) = 0 and p.read_natural_8 (3) = 255
						and p.read_natural_8 (4) = 0 and p.read_natural_8 (6) = 128 and p.read_natural_8 (7) = 128)
				else
					told ("picture_read", False)
				end
			when 11 then
				told ("other_size_refused", a_pixels = default_pointer)
			else
				told ("no_picture_refused", a_pixels = default_pointer)
			end
			next
		end

	heard_cancel (a_status: INTEGER; a_detail: READABLE_STRING_32)
		do
			phone.log.info ("web cancel: " + a_status.out + " " + a_detail.head (300).to_string_8)
			if a_status = 0 and a_detail.same_string ({STRING_32} "canceled") then
				canceled := canceled + 1
			end
		end

	cancel_checked
		do
			told ("canceled_once_each", canceled = 2 and web.waiting_count = 0 and size_of (folder + "/late1") < 0)
			next
		end

feature {NONE} -- Implementation

	told (a_name: STRING; a_good: BOOLEAN)
		do
			t.run (a_name, agent itself (a_good))
		end

	itself (a_value: BOOLEAN): BOOLEAN
		do
			Result := a_value
		end

	hexadecimal (c: CHARACTER_8): INTEGER
			-- The digit `c', 0 to 15.
		do
			if c >= 'a' then
				Result := c.code - ('a').code + 10
			else
				Result := c.code - ('0').code
			end
		end

	size_of (a_path: STRING_8): INTEGER
			-- Bytes in the file at `a_path'; -1 if there is none.
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_name (a_path)
			if l_file.exists then
				Result := l_file.count
			else
				Result := -1
			end
		end

	forget (a_path: STRING_8)
		local
			l_file: RAW_FILE
		do
			create l_file.make_with_name (a_path)
			if l_file.exists then
				l_file.delete
			end
		end

end
